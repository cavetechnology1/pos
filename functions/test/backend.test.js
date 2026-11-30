'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { MemoryStore } = require('../src/store');
const { CaveAccounts, productUidFor } = require('../src/accounts/gateway');
const { StoreService } = require('../src/stores');
const { createApiHandler, createReceiverHandler } = require('../src/http');
const { readConfig } = require('../src/config');
const { Fault } = require('../src/faults');

const T0 = Date.UTC(2026, 10, 30, 10, 0, 0);
const SID = 'S'.repeat(43);
const CSID = 'C'.repeat(43);
const config = {
    local: false,
    projectId: 'cave-pos',
    clientId: 'cave-pos-independent-desktop',
    accountsOrigin: 'https://accounts.cave.technology',
    accountsServiceIdentity: 'accounts@cave-account.iam.gserviceaccount.com',
    accountsAudience: 'https://accounts.cave.technology/api',
    serviceAudience: 'https://pos.cave.technology/api',
    cloudUrl: 'https://cloud.example',
    cloudCallers: ['cave-cloud-runtime@cave-cloud-34d0f.iam.gserviceaccount.com'],
    receiverAudience: 'https://us-central1-cave-pos.cloudfunctions.net/cloudEntitlements',
    localIdentity: '',
};

/** Firebase Auth stand-in: ID tokens are "tok.<uid>.<sid>.<epoch>". */
function fakeAuth() {
    const users = new Map();
    return {
        users,
        revoked: [],
        async createUser(u) {
            if (users.has(u.uid)) throw Object.assign(new Error('x'), { code: 'auth/uid-already-exists' });
            if ([...users.values()].some((x) => x.email === u.email)) throw Object.assign(new Error('x'), { code: 'auth/email-already-exists' });
            users.set(u.uid, { ...u, disabled: false, providerData: [] });
        },
        async getUser(uid) {
            const u = users.get(uid);
            if (!u) throw Object.assign(new Error('x'), { code: 'auth/user-not-found' });
            return u;
        },
        async updateUser(uid, ch) {
            users.set(uid, { ...users.get(uid), ...ch });
        },
        async revokeRefreshTokens(uid) {
            this.revoked.push(uid);
        },
        async createCustomToken(uid, claims) {
            return `custom.${uid}.${claims.cave_sid}.${claims.cave_epoch}`;
        },
        async verifyIdToken(t) {
            const [k, uid, sid, epoch] = t.split('.');
            if (k !== 'tok' || !users.has(uid)) throw new Error('bad');
            const u = users.get(uid);
            return { uid, cave_sid: sid, cave_epoch: Number(epoch), email: u.email, name: u.displayName };
        },
    };
}

function fakeAccounts() {
    const calls = [];
    let renewAnswer = 'ok';
    return {
        calls,
        set renew(v) {
            renewAnswer = v;
        },
        grant: null,
        async post(path, body) {
            calls.push([path, body]);
            if (path === '/broker/redeem') return this.grant;
            if (renewAnswer === 'down') throw new Fault('accounts_unavailable', 503);
            if (renewAnswer === 'denied') throw new Fault('central_sign_in_required', 401);
            return {
                centralUid: body.centralUid,
                productUid: body.productUid,
                projectId: 'cave-pos',
                epoch: body.epoch,
                centralExpiresAt: T0 + 30 * 86400000,
            };
        },
    };
}

/** Cave Cloud stand-in for the product API. */
function fakeCloud() {
    const businesses = new Map();
    const calls = [];
    let down = false;
    let gen = 0;
    const request = async (method, path, body) => {
        calls.push([method, path, body]);
        if (down) throw new Error('cloud_unavailable');
        if (method === 'POST' && path === '/v2/products/pos/businesses') {
            const created = !businesses.has(body.ref);
            businesses.set(body.ref, body);
            return { status: 200, body: { business: { businessId: `pos_${body.ref}` }, created } };
        }
        const m = /^\/v2\/products\/pos\/businesses\/([^/]+)\/entitlement$/.exec(path);
        if (m) {
            if (!businesses.has(m[1])) return { status: 404, body: { error: 'business_not_found' } };
            gen++;
            const payload = {
                v: 1,
                iss: 'cloud.cave.technology',
                kid: 'k1',
                product: 'pos',
                business: `pos_${m[1]}`,
                productRef: m[1],
                owner: businesses.get(m[1]).ownerAccountId,
                plan: 'pos-free',
                planVersion: 1,
                planName: { en: 'Free', ar: 'مجاني' },
                status: 'free',
                features: [],
                limits: { staff: 2 },
                periodEnd: null,
                validUntil: null,
                offlineUntil: null,
                device: null,
                generation: 0,
                issuedAt: T0 + gen,
            };
            return { status: 200, body: { token: 'a'.repeat(30) + '.' + 'b'.repeat(40), payload } };
        }
        if (path === '/v2/products/pos/quote' && body.code === 'BAD') return { status: 409, body: { error: 'discount_invalid', reason: 'expired' } };
        if (path === '/v2/products/pos/checkout') return { status: 200, body: { payment: { paymentId: 'p1', businessId: `pos_${body.ref}` }, url: 'https://whish.example/p1' } };
        if (path.startsWith('/v2/products/pos/payments/')) return { status: 200, body: { payment: { paymentId: 'p1', businessId: 'pos_other' } } };
        return { status: 200, body: { ok: true } };
    };
    return {
        request,
        calls,
        businesses,
        set down(v) {
            down = v;
        },
    };
}

async function setup() {
    let now = T0;
    const store = new MemoryStore();
    const auth = fakeAuth();
    const backchannel = fakeAccounts();
    const cloud = fakeCloud();
    let n = 0;
    const accounts = new CaveAccounts({ config, store, auth, backchannel, now: () => now });
    const stores = new StoreService({ store, cloud: cloud.request, now: () => now, newId: () => 'st' + String(++n).padStart(16, '0') });
    const { productUid } = await accounts.provision({ centralUid: 'central_rana', email: 'rana@example.com', displayName: 'Rana', epoch: 1 });
    backchannel.grant = {
        centralUid: 'central_rana',
        productUid,
        projectId: 'cave-pos',
        sessionId: SID,
        centralSessionId: CSID,
        epoch: 1,
        authTime: T0,
        mfa: false,
        expiresAt: T0 + 3600000,
    };
    const exchange = () =>
        accounts.nativeExchange({ clientId: config.clientId, code: 'c'.repeat(43), verifier: 'v'.repeat(43), redirectUri: 'http://127.0.0.1:53111/cave/callback' });
    return { store, auth, backchannel, cloud, accounts, stores, productUid, exchange, bearer: `Bearer tok.${productUid}.${SID}.1`, at: (ms) => (now = ms) };
}

function call(handler, { method = 'GET', path, headers = {}, body } = {}) {
    return new Promise((resolve) => {
        const res = {
            statusCode: 200,
            status(s) {
                this.statusCode = s;
                return this;
            },
            set() {
                return this;
            },
            json(b) {
                resolve({ status: this.statusCode, body: b });
            },
        };
        handler({ method, path, headers, body, ip: '10.0.0.1' }, res);
    });
}

test('config: off without CAVE_POS_CONFIG, strict when set, local in the emulator', () => {
    assert.equal(readConfig({}), null);
    assert.throws(() => readConfig({ CAVE_POS_CONFIG: '{"clientId":"x"}' }), /invalid_cave_pos_config/);
    const { local, projectId, localIdentity, ...cfg } = config;
    const c = readConfig({ CAVE_POS_CONFIG: JSON.stringify(cfg), GCLOUD_PROJECT: 'cave-pos' });
    assert.equal(c.clientId, 'cave-pos-independent-desktop');
    assert.equal(readConfig({ FUNCTIONS_EMULATOR: 'true' }).local, true);
});

test('provision: stable POS account per Cave account, idempotent, never adopts an email', async () => {
    const { accounts, productUid, auth } = await setup();
    assert.equal(productUid, productUidFor('central_rana'));
    assert.deepEqual(await accounts.provision({ centralUid: 'central_rana', email: 'rana@example.com', displayName: 'Rana S', epoch: 1 }), { productUid });
    assert.equal(auth.users.get(productUid).displayName, 'Rana S');
    await assert.rejects(accounts.provision({ centralUid: 'someone_else', email: 'rana@example.com', epoch: 1 }), /email_in_use/);
    await assert.rejects(accounts.provision({ centralUid: 'x', email: 'not-an-email', epoch: 1 }), /invalid_request/);
});

test('native exchange: exact client and loopback callback; mints a token bound to the Accounts session', async () => {
    const { accounts, exchange, store, productUid, backchannel } = await setup();
    await assert.rejects(
        accounts.nativeExchange({ clientId: 'other', code: 'c'.repeat(43), verifier: 'v'.repeat(43), redirectUri: 'http://127.0.0.1:53111/cave/callback' }),
        /invalid_client/,
    );
    await assert.rejects(
        accounts.nativeExchange({ clientId: config.clientId, code: 'c'.repeat(43), verifier: 'v'.repeat(43), redirectUri: 'http://localhost:53111/cave/callback' }),
        /invalid_request/,
    );
    const r = await exchange();
    assert.deepEqual(r, { customToken: `custom.${productUid}.${SID}.1`, productUid });
    assert.equal(backchannel.calls[0][1].clientId, config.clientId);
    const lease = await store.get(`caveSessions/${SID}`);
    assert.equal(lease.expiresAt, T0 + 3600000);
    assert.equal(lease.revokedAt, null);
    backchannel.grant = { ...backchannel.grant, projectId: 'cave-shops' };
    await assert.rejects(exchange(), /invalid_grant/);
});

test('admission: current lease only; renewed through Accounts near its end; logout and revoke close it', async () => {
    const { accounts, exchange, bearer, at, backchannel, store, productUid, auth } = await setup();
    await assert.rejects(accounts.admit(bearer), /sign_in_required/); // no lease yet
    await exchange();
    const me = await accounts.admit(bearer);
    assert.equal(me.centralUid, 'central_rana');
    assert.equal(me.email, 'rana@example.com');
    assert.equal(backchannel.calls.filter((c) => c[0] === '/broker/session-renew').length, 0);

    at(T0 + 50 * 60000); // 10 minutes left: renew
    const s = await accounts.session(bearer);
    assert.equal(s.expiresAt, T0 + 110 * 60000);
    assert.equal(s.projectId, 'cave-pos');

    at(T0 + 100 * 60000);
    backchannel.renew = 'down'; // Accounts unreachable, window still open: allowed
    assert.equal((await accounts.admit(bearer)).expiresAt, T0 + 110 * 60000);
    at(T0 + 111 * 60000); // window over and Accounts still down
    await assert.rejects(accounts.admit(bearer), /accounts_unavailable/);
    backchannel.renew = 'denied'; // central session ended
    await assert.rejects(accounts.admit(bearer), /central_sign_in_required/);

    backchannel.renew = 'ok';
    await accounts.admit(bearer);
    await accounts.logout(bearer);
    await assert.rejects(accounts.admit(bearer), /sign_in_required/);

    // Sign out everywhere: epoch moves on, the old token is refused.
    await store.set(`caveSessions/${SID}`, { ...(await store.get(`caveSessions/${SID}`)), revokedAt: null });
    await accounts.revoke({ productUid, centralUid: 'central_rana', epoch: 2 });
    assert.deepEqual(auth.revoked, [productUid]);
    await assert.rejects(accounts.admit(bearer), /sign_in_required/);
});

test('stores: owner-only, registered in Cave Cloud with the Cave account as owner, plan check-in kept for offline', async () => {
    const { accounts, exchange, bearer, stores, cloud, store } = await setup();
    await exchange();
    const me = await accounts.admit(bearer);
    const s = await stores.create(me, { name: '  Corner   Market ' });
    assert.equal(s.name, 'Corner Market');
    assert.equal(s.linkedToCloud, true);
    assert.deepEqual(cloud.businesses.get(s.storeId), { ref: s.storeId, name: 'Corner Market', logoUrl: null, ownerAccountId: 'central_rana' });
    assert.equal((await stores.mine(me)).length, 1);
    await assert.rejects(stores.plan({ ...me, uid: 'someone' }, s.storeId), /store_not_found/);

    const p = await stores.plan(me, s.storeId);
    assert.equal(p.stale, false);
    assert.equal(p.record.plan, 'pos-free');
    assert.equal((await store.get(`storePlans/${s.storeId}`)).record.plan, 'pos-free');
    cloud.down = true;
    const kept = await stores.plan(me, s.storeId);
    assert.equal(kept.stale, true);
    assert.equal(kept.record.plan, 'pos-free');
    await assert.rejects(stores.quote(me, s.storeId, { planId: 'pos-pro', cycle: 'monthly', periods: 1 }), /cloud_unavailable/);
});

test('stores: a store Cloud missed is registered later; checkout carries the payer and a per-store key', async () => {
    const { accounts, exchange, bearer, stores, cloud } = await setup();
    await exchange();
    const me = await accounts.admit(bearer);
    cloud.down = true;
    const s = await stores.create(me, { name: 'Late' });
    assert.equal(s.linkedToCloud, false);
    cloud.down = false;
    assert.equal((await stores.daily()).registered, 1);
    const r = await stores.checkout(me, s.storeId, { planId: 'pos-pro', cycle: 'monthly', periods: 1, method: 'whish', key: 'abcdefgh12', expectedFingerprint: 'fp' });
    assert.equal(r.url, 'https://whish.example/p1');
    const sent = cloud.calls.find((c) => c[1] === '/v2/products/pos/checkout')[2];
    assert.equal(sent.key, `${s.storeId}:abcdefgh12`);
    assert.deepEqual(sent.payer, { accountId: 'central_rana', name: 'Rana', email: 'rana@example.com' });
    await assert.rejects(stores.quote(me, s.storeId, { planId: 'pos-pro', cycle: 'monthly', periods: 1, code: 'BAD' }), (e) => e.code === 'discount_invalid' && e.reason === 'expired');
    await assert.rejects(stores.payment(me, s.storeId, 'p1'), /payment_not_found/); // another store's payment
    await assert.rejects(stores.checkout(me, s.storeId, { planId: 'shops-pro', cycle: 'monthly', periods: 1, method: 'whish', key: 'abcdefgh12', expectedFingerprint: 'fp' }), /invalid_request/);
});

test('plan push: newest generation wins, unknown store refused, malformed refused', async () => {
    const { accounts, exchange, bearer, stores } = await setup();
    await exchange();
    const s = await stores.create(await accounts.admit(bearer), { name: 'A' });
    const record = (generation, plan = 'pos-pro') => ({
        v: 1, iss: 'cloud.cave.technology', kid: 'k1', product: 'pos', business: `pos_${s.storeId}`, productRef: s.storeId, owner: 'central_rana',
        plan, planVersion: 1, planName: { en: 'Pro', ar: 'الاحترافي' }, status: 'active', features: ['ANALYTICS'], limits: { staff: 5 },
        periodEnd: T0 + 30 * 86400000, validUntil: T0 + 37 * 86400000, offlineUntil: T0 + 14 * 86400000, device: null, generation, issuedAt: T0 + generation,
    });
    const push = (g, plan) => ({ product: 'pos', businessId: `pos_${s.storeId}`, ref: s.storeId, record: record(g, plan), token: 'a'.repeat(30) + '.' + 'b'.repeat(40), generation: g });
    assert.equal(await stores.receive(push(3)), 'stored');
    assert.equal(await stores.receive(push(2, 'pos-business')), 'stale');
    assert.equal(await stores.receive({ ...push(4), ref: 'stzzzzzzzzzzzzzzzz', businessId: 'pos_stzzzzzzzzzzzzzzzz', record: { ...record(4), productRef: 'stzzzzzzzzzzzzzzzz', business: 'pos_stzzzzzzzzzzzzzzzz' } }), 'unknown_store');
    await assert.rejects(stores.receive({ ...push(5), record: { ...record(5), product: 'shops' } }), /invalid_request/);
});

test('http: routes, desktop-only headers, Accounts-only service calls, receiver needs Cloud', async () => {
    const t = await setup();
    const api = createApiHandler({ config, store: t.store, accounts: t.accounts, stores: t.stores, verifier: { verifyIdToken: async () => { throw new Error('no'); } } });
    const desk = { 'x-cave-request': '1', authorization: t.bearer };
    assert.equal((await call(api, { path: '/api/v1/stores', headers: desk })).status, 401);
    const ex = await call(api, {
        method: 'POST',
        path: '/api/auth/cave/native-exchange',
        headers: { 'x-cave-request': '1', 'content-type': 'application/json' },
        body: { clientId: config.clientId, code: 'c'.repeat(43), verifier: 'v'.repeat(43), redirectUri: 'http://127.0.0.1:53111/cave/callback' },
    });
    assert.equal(ex.status, 200);
    const created = await call(api, { method: 'POST', path: '/api/v1/stores', headers: desk, body: { name: 'Shop' } });
    assert.equal(created.status, 200);
    const id = created.body.store.storeId;
    assert.equal((await call(api, { path: `/api/v1/stores/${id}/plan`, headers: desk })).body.record.plan, 'pos-free');
    assert.equal((await call(api, { path: `/api/v1/stores/${id}/plan`, headers: { ...desk, origin: 'https://evil.example' } })).status, 403);
    assert.equal((await call(api, { path: `/api/v1/stores/${id}/plan`, headers: { authorization: t.bearer } })).status, 400);
    assert.equal((await call(api, { path: '/api/v1/stores/nope/plan', headers: desk })).status, 404);
    assert.equal((await call(api, { method: 'POST', path: '/api/auth/cave/provision', body: {} })).status, 403);
    const session = await call(api, { method: 'POST', path: '/api/auth/cave/session', headers: desk });
    assert.equal(session.body.productUid, t.productUid);

    const off = createApiHandler({ config: null });
    assert.equal((await call(off, { path: '/api/v1/stores' })).body.error, 'pos_online_unavailable');

    const receiver = createReceiverHandler({ config, stores: t.stores, verifier: { verifyIdToken: async () => ({ getPayload: () => ({ email_verified: true, email: 'intruder@x.iam.gserviceaccount.com' }) }) } });
    assert.equal((await call(receiver, { method: 'POST', path: '/', headers: { authorization: 'Bearer ' + 'x'.repeat(40) }, body: {} })).status, 401);
    const cloudReceiver = createReceiverHandler({ config, stores: t.stores, verifier: { verifyIdToken: async () => ({ getPayload: () => ({ email_verified: true, email: config.cloudCallers[0] }) }) } });
    assert.equal((await call(cloudReceiver, { method: 'POST', path: '/', headers: { authorization: 'Bearer ' + 'x'.repeat(40) }, body: { bad: 1 } })).status, 400);
});
