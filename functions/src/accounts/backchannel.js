'use strict';
const { Fault } = require('../faults');

const PATHS = ['/broker/redeem', '/broker/session-renew'];

/**
 * Server-to-server calls to Cave Accounts. In the cloud this function's own
 * identity signs a Google ID token for the Accounts audience (no stored
 * secret); in the emulator a fixed header is sent instead.
 * A 401/403 from Accounts is `central_sign_in_required`; anything else that
 * fails is `accounts_unavailable`.
 */
function createBackchannel(config, { fetchImpl = globalThis.fetch, idToken } = {}) {
    let token = idToken;
    if (!token && !config.local) {
        const { GoogleAuth } = require('google-auth-library');
        const auth = new GoogleAuth();
        token = async () => (await auth.getIdTokenClient(config.accountsAudience)).idTokenProvider.fetchIdToken(config.accountsAudience);
    }
    return {
        async post(path, body) {
            if (!PATHS.includes(path)) throw new Fault('invalid_request');
            const headers = { 'content-type': 'application/json', 'x-cave-request': '1' };
            if (config.local) headers['x-cave-local-service'] = config.localIdentity;
            else headers.authorization = `Bearer ${await token()}`;
            let res;
            try {
                res = await fetchImpl(`${config.accountsOrigin}/api${path}`, {
                    method: 'POST',
                    redirect: 'error',
                    headers,
                    body: JSON.stringify(body),
                    signal: AbortSignal.timeout(10000),
                });
            } catch {
                throw new Fault('accounts_unavailable', 503);
            }
            if (res.status === 401 || res.status === 403) throw new Fault('central_sign_in_required', 401);
            if (!res.ok) throw new Fault('accounts_unavailable', 503);
            try {
                return await res.json();
            } catch {
                throw new Fault('accounts_unavailable', 503);
            }
        },
    };
}

/** A provision, status or revoke call must come from Cave Accounts. */
async function verifyAccountsCaller(config, headers, verifier) {
    if (config.local) {
        if (headers['x-cave-local-service'] !== config.localIdentity) throw new Fault('invalid_client', 403);
        return;
    }
    const token = String(headers.authorization || '').replace(/^Bearer /, '');
    const client = verifier || new (require('google-auth-library').OAuth2Client)();
    const ticket = await client.verifyIdToken({ idToken: token, audience: config.serviceAudience }).catch(() => null);
    const p = ticket?.getPayload();
    if (
        !p ||
        p.email_verified !== true ||
        p.email !== config.accountsServiceIdentity ||
        !['https://accounts.google.com', 'accounts.google.com'].includes(p.iss)
    )
        throw new Fault('invalid_client', 403);
}

module.exports = { createBackchannel, verifyAccountsCaller };
