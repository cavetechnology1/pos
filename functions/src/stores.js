'use strict';
const { randomBytes } = require('node:crypto');
const { Fault } = require('./faults');
const { validatePush, validRecord, shouldReplace } = require('./cloud/record');

/**
 * Cave POS stores and their Cave Cloud plan.
 *
 *   stores/{storeId}      { storeId, name, ownerUid, ownerCentralUid, createdAt, updatedAt, cloud: { registered, error } }
 *   storePlans/{storeId}  { record, token, generation, receivedAt }   newest plan record from Cloud
 *
 * A store is the business Cave Cloud bills (`productRef` = storeId). The till
 * links to one store and keeps the signed plan record locally; everything it
 * sells and stores stays on the till. Money rule (as for Shops): prices,
 * discounts, Whish, receipts and activation all happen in Cave Cloud; this
 * backend only forwards and never stores a payment.
 */
const STORE_ID = /^st[A-Za-z0-9_-]{16}$/;
const PLAN = /^pos-[a-z0-9-]{1,55}$/;
const PAYMENT = /^[A-Za-z0-9_-]{1,80}$/;
const RECEIPT = /^[A-Z][A-Z0-9]{1,11}-\d{4}-\d{4,}$/;
const KEY = /^[A-Za-z0-9_-]{8,80}$/;
const MAX_STORES = 10;
const isObj = (v) => v && typeof v === 'object' && !Array.isArray(v);

function storeName(v) {
    const name = typeof v === 'string' ? v.trim().replace(/\s+/g, ' ') : '';
    if (name.length < 1 || name.length > 80) throw new Fault('invalid_name');
    return name;
}

/** A Cloud answer -> result, or a Fault with Cloud's error code (5xx / unreachable -> cloud_unavailable). */
function cloudResult(r) {
    if (r.status >= 200 && r.status < 300 && isObj(r.body)) return r.body;
    if (r.status === 409 && r.body?.error === 'discount_invalid') {
        const f = new Fault('discount_invalid', 409);
        f.reason = typeof r.body.reason === 'string' ? r.body.reason : 'not_found';
        throw f;
    }
    if (r.status >= 400 && r.status < 500 && typeof r.body?.error === 'string' && /^[a-z_]{3,60}$/.test(r.body.error))
        throw new Fault(r.body.error, r.status === 401 || r.status === 403 ? 503 : r.status);
    throw new Fault('cloud_unavailable', 503);
}

class StoreService {
    /**
     * @param {object} o
     * @param {object} o.store  FirestoreStore / MemoryStore
     * @param {Function} o.cloud createCloudClient() request function
     * @param {() => number} [o.now]
     * @param {() => string} [o.newId]
     */
    constructor({ store, cloud, now = Date.now, newId = () => 'st' + randomBytes(12).toString('base64url') }) {
        Object.assign(this, { store, cloud, now, newId });
    }

    async call(method, path, body) {
        let r;
        try {
            r = await this.cloud(method, path, body);
        } catch {
            throw new Fault('cloud_unavailable', 503);
        }
        return cloudResult(r);
    }

    view(s) {
        return { storeId: s.storeId, name: s.name, createdAt: s.createdAt, linkedToCloud: s.cloud?.registered === true };
    }

    async mine(person) {
        const list = await this.store.list('stores', 'ownerUid', person.uid, MAX_STORES + 1);
        return list.filter((s) => !s.closedAt).sort((a, b) => a.createdAt - b.createdAt).map((s) => this.view(s));
    }

    /** The person's own store (owner only for now; staff use the till's local accounts). */
    async owned(person, storeId) {
        if (typeof storeId !== 'string' || !STORE_ID.test(storeId)) throw new Fault('store_not_found', 404);
        const s = await this.store.get(`stores/${storeId}`);
        if (!s || s.closedAt || s.ownerUid !== person.uid) throw new Fault('store_not_found', 404);
        return s;
    }

    async create(person, body) {
        const name = storeName(isObj(body) ? body.name : null);
        if ((await this.mine(person)).length >= MAX_STORES) throw new Fault('too_many_stores', 409);
        const now = this.now();
        const storeId = this.newId();
        const s = {
            storeId,
            name,
            ownerUid: person.uid,
            ownerCentralUid: person.centralUid,
            createdAt: now,
            updatedAt: now,
            closedAt: null,
            cloud: { registered: false, error: null, at: null },
        };
        await this.store.atomic(async (tx) => {
            if (await tx.get(`stores/${storeId}`)) throw new Fault('try_again', 409);
            tx.set(`stores/${storeId}`, s);
        });
        await this.register(storeId).catch(() => {}); // retried by the next plan check and the daily job
        return this.view((await this.store.get(`stores/${storeId}`)) || s);
    }

    async rename(person, storeId, body) {
        const name = storeName(isObj(body) ? body.name : null);
        await this.owned(person, storeId);
        await this.store.atomic(async (tx) => {
            const s = await tx.get(`stores/${storeId}`);
            tx.set(`stores/${storeId}`, { ...s, name, updatedAt: this.now() });
        });
        await this.register(storeId).catch(() => {});
        return this.view(await this.store.get(`stores/${storeId}`));
    }

    /** Register (or update) the store as a Cave Cloud business; owner = the Cave account. */
    async register(storeId) {
        const s = await this.store.get(`stores/${storeId}`);
        if (!s) return 'missing';
        let error = null;
        try {
            if (s.closedAt) await this.call('POST', `/v2/products/pos/businesses/${encodeURIComponent(storeId)}/close`, {});
            else
                await this.call('POST', '/v2/products/pos/businesses', {
                    ref: storeId,
                    name: s.name,
                    logoUrl: null,
                    ownerAccountId: s.ownerCentralUid,
                });
        } catch (e) {
            error = e?.code || 'cloud_unavailable';
        }
        await this.store.atomic(async (tx) => {
            const cur = await tx.get(`stores/${storeId}`);
            if (cur) tx.set(`stores/${storeId}`, { ...cur, cloud: { registered: !error, error, at: this.now() } });
        });
        if (error) throw new Fault(error, 503);
        return 'registered';
    }

    async ensureRegistered(s) {
        if (s.cloud?.registered !== true) await this.register(s.storeId);
    }

    /**
     * The till's check-in: the newest signed plan record, fetched from Cloud so
     * the offline window starts now. When Cloud cannot be reached the last
     * record received is returned with `stale: true`.
     */
    async plan(person, storeId) {
        const s = await this.owned(person, storeId);
        try {
            await this.ensureRegistered(s);
            const r = await this.call('GET', `/v2/products/pos/businesses/${encodeURIComponent(storeId)}/entitlement`);
            if (!validRecord(r.payload) || r.payload.productRef !== storeId) throw new Fault('cloud_unavailable', 503);
            await this.keep({ ref: storeId, record: r.payload, token: r.token ?? null, generation: r.payload.generation });
            return { record: r.payload, token: r.token ?? null, stale: false };
        } catch (e) {
            const kept = await this.store.get(`storePlans/${storeId}`);
            if (kept && e?.code === 'cloud_unavailable') return { record: kept.record, token: kept.token, stale: true };
            throw e;
        }
    }

    async keep(body) {
        return this.store.atomic(async (tx) => {
            const s = await tx.get(`stores/${body.ref}`);
            if (!s) return 'unknown_store';
            const path = `storePlans/${body.ref}`;
            const existing = await tx.get(path);
            if (!shouldReplace(existing, body)) return 'stale';
            tx.set(path, { record: body.record, token: body.token, generation: body.generation, receivedAt: this.now() });
            return 'stored';
        });
    }

    /** Cloud's push (cloudEntitlements receiver), already authenticated. */
    async receive(body) {
        return this.keep(validatePush(body));
    }

    async plans(person, storeId) {
        await this.ensureRegistered(await this.owned(person, storeId));
        return this.call('GET', `/v2/products/pos/plans?ref=${encodeURIComponent(storeId)}`);
    }

    term(body) {
        if (!isObj(body) || typeof body.planId !== 'string' || !PLAN.test(body.planId)) throw new Fault('invalid_request');
        if (!['monthly', 'yearly'].includes(body.cycle) || !Number.isInteger(body.periods)) throw new Fault('invalid_request');
        const code = body.code === undefined || body.code === null || body.code === '' ? null : String(body.code).slice(0, 40);
        return { planId: body.planId, cycle: body.cycle, periods: body.periods, code };
    }

    async quote(person, storeId, body) {
        await this.ensureRegistered(await this.owned(person, storeId));
        return this.call('POST', '/v2/products/pos/quote', { ref: storeId, ...this.term(body) });
    }

    /** Whish: answers the payment page URL (the till opens it in the browser). Cash: a request an admin approves. */
    async checkout(person, storeId, body) {
        await this.ensureRegistered(await this.owned(person, storeId));
        const t = this.term(body);
        if (!['whish', 'cash'].includes(body.method) || typeof body.key !== 'string' || !KEY.test(body.key))
            throw new Fault('invalid_request');
        if (typeof body.expectedFingerprint !== 'string' || body.expectedFingerprint.length > 200) throw new Fault('invalid_request');
        return this.call('POST', '/v2/products/pos/checkout', {
            ref: storeId,
            ...t,
            method: body.method,
            key: `${storeId}:${body.key}`,
            expectedFingerprint: body.expectedFingerprint,
            payer: { accountId: person.centralUid, name: person.name, email: person.email },
        });
    }

    async payment(person, storeId, paymentId) {
        await this.owned(person, storeId);
        if (typeof paymentId !== 'string' || !PAYMENT.test(paymentId)) throw new Fault('payment_not_found', 404);
        const r = await this.call('GET', `/v2/products/pos/payments/${encodeURIComponent(paymentId)}`);
        if (r.payment?.businessId !== `pos_${storeId}`) throw new Fault('payment_not_found', 404);
        return r;
    }

    async billing(person, storeId) {
        await this.ensureRegistered(await this.owned(person, storeId));
        return this.call('GET', `/v2/products/pos/businesses/${encodeURIComponent(storeId)}/billing`);
    }

    async receipt(person, storeId, number) {
        await this.owned(person, storeId);
        if (typeof number !== 'string' || !RECEIPT.test(number)) throw new Fault('receipt_not_found', 404);
        return this.call('GET', `/v2/products/pos/businesses/${encodeURIComponent(storeId)}/receipts/${encodeURIComponent(number)}`);
    }

    async setRenew(person, storeId, body) {
        await this.owned(person, storeId);
        if (!isObj(body) || typeof body.renew !== 'boolean') throw new Fault('invalid_request');
        return this.call('POST', `/v2/products/pos/businesses/${encodeURIComponent(storeId)}/renew`, { renew: body.renew });
    }

    /**
     * Once a day: Cloud's daily run (renewal reminders, plan ends, emails),
     * then register any store Cloud does not know yet and refresh its record.
     */
    async daily(log = console) {
        const result = { daily: false, registered: 0, failures: 0 };
        try {
            await this.call('POST', '/v2/products/pos/daily', {});
            result.daily = true;
        } catch (e) {
            log.warn?.('pos_daily_cloud_failed', e?.code || e?.message);
        }
        for await (const s of this.store.all('stores')) {
            if (s.cloud?.registered === true && !s.closedAt) continue;
            try {
                await this.register(s.storeId);
                result.registered++;
            } catch {
                result.failures++;
            }
        }
        return result;
    }
}

module.exports = { StoreService, STORE_ID };
