'use strict';
const { Fault, digest } = require('../faults');

/**
 * Cave Accounts sign-in for the Cave POS desktop app (public native client,
 * PKCE, loopback callback). Reference: Cave AI's gateway and the Accounts
 * product guide (accounts docs/product-integration.md).
 *
 *  Desktop (the till, after the person approved in the browser):
 *    POST /api/auth/cave/native-exchange  { clientId, code, verifier, redirectUri } -> { customToken, productUid }
 *    POST /api/auth/cave/session          Bearer <Firebase ID token>                 -> { productUid, projectId, expiresAt }
 *    POST /api/auth/cave/logout           Bearer <Firebase ID token>                 -> { ok }
 *  Cave Accounts only (service identity):
 *    POST /api/auth/cave/provision        first sign-in creates the POS account
 *    POST /api/auth/cave/status           is the account usable
 *    POST /api/auth/cave/revoke           sign out everywhere (epoch bump)
 *
 * A POS account is only ever created by Accounts' provision call, and a
 * request is admitted only with a current lease `caveSessions/{cave_sid}`:
 * a one-hour window inside a rolling 30-day session, renewed with Accounts
 * (`/broker/session-renew`) so a central sign-out reaches POS within the hour.
 */
const WINDOW_MS = 3600000;
const LIFETIME_MS = 30 * 86400000;
const RENEW_WHEN_REMAINING_MS = 20 * 60000;
const SID = /^[A-Za-z0-9_-]{43}$/;
const UID = /^[A-Za-z0-9:_-]{1,128}$/;
const CODE = /^[A-Za-z0-9_-]{43}$/;
const VERIFIER = /^[A-Za-z0-9._~-]{43,128}$/;
const LOOPBACK = /^http:\/\/127\.0\.0\.1:([0-9]{4,5})\/cave\/callback$/;
const EMAIL = /^[^\s@]{1,64}@[^\s@]{1,255}$/;

/** The POS account Accounts links a central identity to: stable, so a repeated provision finds the same one. */
const productUidFor = (centralUid) => `cave_${digest(`cave-pos:${centralUid}`).slice(0, 40)}`;

const isObj = (v) => v && typeof v === 'object' && !Array.isArray(v);
function exact(body, keys) {
    if (!isObj(body) || Object.keys(body).sort().join() !== [...keys].sort().join()) throw new Fault('invalid_request');
    return body;
}

class CaveAccounts {
    /**
     * @param {object} o
     * @param {object} o.config     readConfig()
     * @param {object} o.store      FirestoreStore / MemoryStore
     * @param {object} o.auth       firebase-admin Auth (createCustomToken, getUser, createUser, updateUser, revokeRefreshTokens, verifyIdToken)
     * @param {object} o.backchannel createBackchannel()
     * @param {() => number} [o.now]
     */
    constructor({ config, store, auth, backchannel, now = Date.now }) {
        Object.assign(this, { config, store, auth, backchannel, now });
    }

    /** Desktop: redeem the authorization code server to server and mint the POS sign-in token. */
    async nativeExchange(body) {
        const input = exact(body, ['clientId', 'code', 'verifier', 'redirectUri']);
        if (input.clientId !== this.config.clientId) throw new Fault('invalid_client', 403);
        const port = LOOPBACK.exec(String(input.redirectUri))?.[1];
        if (!CODE.test(String(input.code)) || !VERIFIER.test(String(input.verifier)) || !port || +port < 1024 || +port > 65535)
            throw new Fault('invalid_request');
        const grant = await this.backchannel.post('/broker/redeem', {
            code: input.code,
            verifier: input.verifier,
            redirectUri: input.redirectUri,
            clientId: this.config.clientId,
        });
        const now = this.now();
        if (
            !isObj(grant) ||
            grant.projectId !== this.config.projectId ||
            !UID.test(String(grant.productUid)) ||
            !UID.test(String(grant.centralUid)) ||
            !SID.test(String(grant.sessionId)) ||
            !SID.test(String(grant.centralSessionId)) ||
            !Number.isInteger(grant.epoch) ||
            !(grant.expiresAt > now)
        )
            throw new Fault('invalid_grant');
        const user = await this.auth.getUser(grant.productUid).catch(() => null);
        if (!user || user.disabled) throw new Fault('source_account_unavailable', 403);
        const mapping = await this.store.get(`accountAdmission/${grant.productUid}`);
        if (!mapping || mapping.centralUid !== grant.centralUid || mapping.state !== 'central-managed' || mapping.epoch !== grant.epoch)
            throw new Fault('activation_required', 403);
        await this.store.set(`caveSessions/${grant.sessionId}`, {
            productUid: grant.productUid,
            centralUid: grant.centralUid,
            centralSessionId: grant.centralSessionId,
            epoch: grant.epoch,
            authTime: Number.isFinite(grant.authTime) ? grant.authTime : now,
            mfa: grant.mfa === true,
            createdAt: now,
            expiresAt: Math.min(now + WINDOW_MS, grant.expiresAt),
            renewableUntil: now + LIFETIME_MS,
            cleanupAt: new Date(now + LIFETIME_MS + 86400000),
            revokedAt: null,
        });
        const customToken = await this.auth.createCustomToken(grant.productUid, { cave_sid: grant.sessionId, cave_epoch: grant.epoch });
        return { customToken, productUid: grant.productUid };
    }

    /**
     * Admit a desktop request: Firebase ID token of this project, minted by
     * nativeExchange, with a current lease (renewed through Accounts when it is
     * close to its end). Returns the person: { uid, centralUid, email, name, expiresAt }.
     */
    async admit(authorization) {
        const bearer = String(authorization || '');
        if (!/^Bearer [A-Za-z0-9._~+/=-]{20,8192}$/.test(bearer)) throw new Fault('sign_in_required', 401);
        const token = await this.auth.verifyIdToken(bearer.slice(7), true).catch(() => null);
        if (!token || !SID.test(String(token.cave_sid)) || !Number.isInteger(token.cave_epoch)) throw new Fault('sign_in_required', 401);
        const path = `caveSessions/${token.cave_sid}`;
        const [lease, policy] = await Promise.all([this.store.get(path), this.store.get(`accountAdmission/${token.uid}`)]);
        const at = this.now();
        if (!this.usable(lease, policy, token)) throw new Fault('sign_in_required', 401);
        let expiresAt = lease.expiresAt;
        if (lease.expiresAt - at <= RENEW_WHEN_REMAINING_MS) {
            if (!(lease.renewableUntil > at)) throw new Fault('sign_in_required', 401);
            expiresAt = await this.renew(path, lease, policy, token).catch((e) => {
                // Accounts unreachable: a window that is still open stays usable.
                if (e?.code === 'accounts_unavailable' && lease.expiresAt > at) return lease.expiresAt;
                throw e;
            });
        }
        return {
            uid: token.uid,
            centralUid: policy.centralUid,
            email: typeof token.email === 'string' && EMAIL.test(token.email) ? token.email : null,
            name: typeof token.name === 'string' ? token.name.slice(0, 120) : null,
            expiresAt,
        };
    }

    usable(lease, policy, token) {
        return !!(
            lease &&
            policy &&
            policy.state === 'central-managed' &&
            policy.epoch === token.cave_epoch &&
            lease.productUid === token.uid &&
            lease.centralUid === policy.centralUid &&
            lease.epoch === policy.epoch &&
            lease.revokedAt === null
        );
    }

    async renew(path, lease, policy, token) {
        const central = await this.backchannel.post('/broker/session-renew', {
            clientId: this.config.clientId,
            centralSessionId: lease.centralSessionId,
            centralUid: lease.centralUid,
            productUid: token.uid,
            epoch: policy.epoch,
        });
        const at = this.now();
        if (
            !isObj(central) ||
            central.centralUid !== lease.centralUid ||
            central.productUid !== token.uid ||
            central.epoch !== policy.epoch ||
            central.projectId !== this.config.projectId ||
            !(central.centralExpiresAt > at)
        )
            throw new Fault('accounts_unavailable', 503);
        return this.store.atomic(async (tx) => {
            const [current, currentPolicy] = await Promise.all([tx.get(path), tx.get(`accountAdmission/${token.uid}`)]);
            if (!this.usable(current, currentPolicy, token)) throw new Fault('sign_in_required', 401);
            const expiresAt = Math.max(current.expiresAt, Math.min(at + WINDOW_MS, central.centralExpiresAt, current.renewableUntil));
            tx.set(path, { ...current, expiresAt, renewedAt: at });
            return expiresAt;
        });
    }

    /** Desktop: the current admission window (the till asks before online work). */
    async session(authorization) {
        const person = await this.admit(authorization);
        return { productUid: person.uid, projectId: this.config.projectId, expiresAt: person.expiresAt };
    }

    /** Desktop: end this lease. The till's local data and staff session are untouched. */
    async logout(authorization) {
        const bearer = String(authorization || '');
        const token = /^Bearer \S{20,8192}$/.test(bearer) ? await this.auth.verifyIdToken(bearer.slice(7)).catch(() => null) : null;
        if (!token || !SID.test(String(token.cave_sid))) return { ok: true };
        const path = `caveSessions/${token.cave_sid}`;
        await this.store.atomic(async (tx) => {
            const lease = await tx.get(path);
            if (lease && lease.productUid === token.uid && lease.revokedAt === null) tx.set(path, { ...lease, revokedAt: this.now() });
        });
        return { ok: true };
    }

    /** Accounts: first sign-in creates the POS account (idempotent; never adopts someone else's). */
    async provision(body) {
        if (!isObj(body)) throw new Fault('invalid_request');
        const { centralUid, email, epoch } = body;
        const displayName = typeof body.displayName === 'string' ? body.displayName.slice(0, 200) : '';
        if (
            Object.keys(body).some((k) => !['centralUid', 'email', 'displayName', 'epoch'].includes(k)) ||
            !UID.test(String(centralUid)) ||
            typeof email !== 'string' ||
            !EMAIL.test(email) ||
            !Number.isInteger(epoch) ||
            epoch < 0
        )
            throw new Fault('invalid_request');
        const productUid = productUidFor(centralUid);
        try {
            await this.auth.createUser({ uid: productUid, email, emailVerified: true, ...(displayName ? { displayName } : {}) });
        } catch (error) {
            if (error?.code === 'auth/email-already-exists') throw new Fault('email_in_use', 409);
            if (error?.code !== 'auth/uid-already-exists') throw error;
        }
        await this.store.atomic(async (tx) => {
            const path = `accountAdmission/${productUid}`;
            const existing = await tx.get(path);
            if (existing && existing.centralUid !== centralUid) throw new Fault('identity_mismatch', 409);
            if (existing && (existing.epoch > epoch || existing.state === 'revoking')) return;
            tx.set(path, { centralUid, epoch, state: 'central-managed' });
        });
        // Accounts provisions at every sign-in: keep name and email in step (best effort).
        try {
            const user = await this.auth.getUser(productUid);
            if (displayName && displayName !== (user.displayName || '')) await this.auth.updateUser(productUid, { displayName });
            if (email !== (user.email || '')) await this.auth.updateUser(productUid, { email }).catch(() => {});
        } catch (e) {
            console.error('cave_profile_sync_failed', e?.message);
        }
        return { productUid };
    }

    /** Accounts: can this account sign in. */
    async status(body) {
        const productUid = isObj(body) ? body.productUid : null;
        if (!UID.test(String(productUid))) throw new Fault('invalid_request');
        const [user, admission] = await Promise.all([this.auth.getUser(productUid), this.store.get(`accountAdmission/${productUid}`)]);
        const providers = (user.providerData || []).map((p) => [p.providerId, p.uid]).sort((a, b) => a.join(':').localeCompare(b.join(':')));
        return {
            projectId: this.config.projectId,
            productUid,
            disabled: user.disabled,
            email: user.email || '',
            emailVerified: user.emailVerified,
            tokensValidAfterTime: Date.parse(user.tokensValidAfterTime || '1970-01-01'),
            providerDigest: digest(JSON.stringify(providers)),
            admissionEnforced: admission?.state === 'central-managed',
        };
    }

    /** Accounts: sign out everywhere. Admission stays closed until the Auth side effect has succeeded. */
    async revoke(body) {
        const input = exact(body, ['productUid', 'centralUid', 'epoch']);
        if (!UID.test(String(input.productUid)) || !UID.test(String(input.centralUid)) || !Number.isInteger(input.epoch) || input.epoch < 1)
            throw new Fault('invalid_request');
        const path = `accountAdmission/${input.productUid}`;
        const receipt = `caveRevocations/${digest(`${input.productUid}:${input.epoch}`)}`;
        const run = await this.store.atomic(async (tx) => {
            const [existing, prior] = await Promise.all([tx.get(path), tx.get(receipt)]);
            if (!existing || existing.centralUid !== input.centralUid) throw new Fault('identity_mismatch', 403);
            if (existing.epoch > input.epoch || prior?.status === 'done') return false;
            tx.set(path, { ...existing, epoch: input.epoch, state: 'revoking' });
            tx.set(receipt, { status: 'pending' });
            return true;
        });
        if (!run) return { ok: true };
        await this.auth.revokeRefreshTokens(input.productUid);
        await this.store.atomic(async (tx) => {
            const current = await tx.get(path);
            if (current?.epoch === input.epoch) tx.set(path, { ...current, state: 'central-managed' });
            tx.set(receipt, { status: 'done' });
        });
        return { ok: true };
    }
}

module.exports = { CaveAccounts, productUidFor, WINDOW_MS, LIFETIME_MS };
