'use strict';
const { Fault, rateLimit } = require('./faults');
const { verifyAccountsCaller } = require('./accounts/backchannel');

/**
 * The `api` function (Hosting rewrites /api/** to it on pos.cave.technology).
 *
 * Sign-in (see accounts/gateway.js):
 *   POST /api/auth/cave/native-exchange | session | logout       the till
 *   POST /api/auth/cave/provision | status | revoke               Cave Accounts only
 *
 * The till (Bearer Firebase ID token of a Cave account, X-Cave-Request: 1):
 *   GET  /api/v1/stores                                   my stores
 *   POST /api/v1/stores                  { name }          new store (registered in Cave Cloud)
 *   POST /api/v1/stores/{id}             { name }          rename
 *   GET  /api/v1/stores/{id}/plan                          signed plan record (check-in)
 *   GET  /api/v1/stores/{id}/plans                         plans for this store
 *   POST /api/v1/stores/{id}/quote       { planId, cycle, periods, code }
 *   POST /api/v1/stores/{id}/checkout    { planId, cycle, periods, code, method, key, expectedFingerprint }
 *   GET  /api/v1/stores/{id}/payments/{paymentId}
 *   GET  /api/v1/stores/{id}/billing                       plan, payments, receipts
 *   GET  /api/v1/stores/{id}/receipts/{number}
 *   POST /api/v1/stores/{id}/renew       { renew }
 */
function send(res, status, body) {
    res.status(status);
    res.set({ 'cache-control': 'no-store', 'x-content-type-options': 'nosniff', 'referrer-policy': 'no-referrer' });
    res.json(body);
}

function createApiHandler({ config, store, accounts, stores, verifier }) {
    return async (req, res) => {
        try {
            if (!config || !accounts || !stores) throw new Fault('pos_online_unavailable', 503);
            const parts = String(req.path || '/').replace(/\/+$/, '').split('/').filter(Boolean);
            if (parts[0] !== 'api') throw new Fault('not_found', 404);
            const headers = Object.fromEntries(Object.entries(req.headers || {}).map(([k, v]) => [k.toLowerCase(), v]));
            if (Buffer.byteLength(JSON.stringify(req.body ?? {})) > 16384) throw new Fault('request_too_large', 413);
            const body = req.body && typeof req.body === 'object' ? req.body : {};

            // ---- sign-in
            if (parts[1] === 'auth' && parts[2] === 'cave' && parts.length === 4 && req.method === 'POST') {
                const action = parts[3];
                if (['provision', 'status', 'revoke'].includes(action)) {
                    await verifyAccountsCaller(config, headers, verifier);
                    await rateLimit(store, 'accounts-service', 'accounts', 120, 60000);
                    return send(res, 200, await accounts[action](body));
                }
                desktopOnly(headers);
                if (action === 'native-exchange') {
                    await rateLimit(store, 'native-exchange', req.ip || 'unknown', 30, 60000);
                    return send(res, 200, await accounts.nativeExchange(body));
                }
                if (action === 'session') return send(res, 200, await accounts.session(headers.authorization));
                if (action === 'logout') return send(res, 200, await accounts.logout(headers.authorization));
                throw new Fault('not_found', 404);
            }

            // ---- the till
            if (parts[1] !== 'v1' || parts[2] !== 'stores') throw new Fault('not_found', 404);
            desktopOnly(headers);
            const person = await accounts.admit(headers.authorization);
            await rateLimit(store, 'desktop', person.uid, 120, 60000);
            const [, , , id, action, arg] = parts;
            const get = req.method === 'GET';
            const post = req.method === 'POST';
            if (!id) {
                if (get) return send(res, 200, { stores: await stores.mine(person) });
                if (post) return send(res, 200, { store: await stores.create(person, body) });
            } else if (!action) {
                if (post) return send(res, 200, { store: await stores.rename(person, id, body) });
            } else if (parts.length === 5) {
                if (get && action === 'plan') return send(res, 200, await stores.plan(person, id));
                if (get && action === 'plans') return send(res, 200, await stores.plans(person, id));
                if (get && action === 'billing') return send(res, 200, await stores.billing(person, id));
                if (post && action === 'quote') return send(res, 200, await stores.quote(person, id, body));
                if (post && action === 'checkout') return send(res, 200, await stores.checkout(person, id, body));
                if (post && action === 'renew') return send(res, 200, await stores.setRenew(person, id, body));
            } else if (parts.length === 6) {
                if (get && action === 'payments') return send(res, 200, await stores.payment(person, id, arg));
                if (get && action === 'receipts') return send(res, 200, await stores.receipt(person, id, arg));
            }
            throw new Fault('not_found', 404);
        } catch (e) {
            if (e instanceof Fault) {
                const out = { error: e.code };
                if (e.reason) out.reason = e.reason;
                return send(res, e.status, out);
            }
            console.error('pos_api_failed', e?.message);
            return send(res, 503, { error: 'pos_online_unavailable' });
        }
    };
}

/** The till is not a browser: it sends X-Cave-Request and never an Origin or cookies. */
function desktopOnly(headers) {
    if (headers.origin || headers.cookie) throw new Fault('browser_request_rejected', 403);
    if (headers['x-cave-request'] !== '1') throw new Fault('invalid_request');
}

/** Cave Cloud's plan push. Only the Cloud runtime service account may call it. */
function createReceiverHandler({ config, stores, verifier }) {
    return async (req, res) => {
        const reply = (status, body) => send(res, status, body);
        try {
            if (!config || !stores) return reply(503, { error: 'unavailable' });
            if (req.method !== 'POST') return reply(405, { error: 'method' });
            const headers = Object.fromEntries(Object.entries(req.headers || {}).map(([k, v]) => [k.toLowerCase(), v]));
            if (headers.cookie || headers.origin) return reply(403, { error: 'browser_request_rejected' });
            if (!config.local) {
                const bearer = String(headers.authorization || '');
                if (!/^Bearer [A-Za-z0-9._~+/=-]{20,8192}$/.test(bearer)) return reply(401, { error: 'unauthenticated' });
                const client = verifier || new (require('google-auth-library').OAuth2Client)();
                const ticket = await client.verifyIdToken({ idToken: bearer.slice(7), audience: config.receiverAudience }).catch(() => null);
                const p = ticket?.getPayload();
                if (!p || p.email_verified !== true || !config.cloudCallers.includes(p.email)) return reply(401, { error: 'unauthenticated' });
            }
            let result;
            try {
                result = await stores.receive(req.body);
            } catch (e) {
                if (e?.message === 'invalid_request') return reply(400, { error: 'invalid_request' });
                throw e;
            }
            if (result === 'unknown_store') return reply(404, { error: 'unknown_store' });
            return reply(200, { ok: true, result });
        } catch (e) {
            console.error('pos_plan_push_failed', e?.message);
            return reply(500, { error: 'internal_error' });
        }
    };
}

module.exports = { createApiHandler, createReceiverHandler };
