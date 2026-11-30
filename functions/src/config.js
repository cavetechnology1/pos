'use strict';

/**
 * CAVE_POS_CONFIG (JSON, set in functions/.env.cave-pos), every key required:
 *
 *   accountsOrigin          https://accounts.cave.technology
 *   clientId                cave-pos-independent-desktop (the Accounts client of the till)
 *   accountsServiceIdentity service account Cave Accounts runs as (it calls provision/status/revoke)
 *   accountsAudience        audience of the ID token this backend sends to Accounts
 *   serviceAudience         audience of the ID token Accounts sends here (https://pos.cave.technology/api)
 *   cloudUrl                Cave Cloud core URL (the cloudCore function), no trailing slash
 *   cloudCallers            service accounts Cave Cloud runs as (it pushes plan records)
 *   receiverAudience        audience Cloud uses for the push: the cloudEntitlements function URL
 *
 * Without it the backend answers 503 (`pos_online_unavailable`); the till keeps
 * working offline either way. In the emulator a local config is used instead.
 */
const KEYS = [
    'accountsAudience',
    'accountsOrigin',
    'accountsServiceIdentity',
    'clientId',
    'cloudCallers',
    'cloudUrl',
    'receiverAudience',
    'serviceAudience',
];
const HTTPS = /^https:\/\/[^\s/?#]+(\/[^\s?#]*)?$/;
const SA = /^[a-z0-9-]+@[a-z0-9.-]+\.gserviceaccount\.com$/;

function readConfig(env = process.env) {
    if (env.FUNCTIONS_EMULATOR === 'true') return localConfig(env);
    const raw = env.CAVE_POS_CONFIG;
    if (!raw) return null;
    const c = JSON.parse(raw);
    const ok =
        c &&
        typeof c === 'object' &&
        Object.keys(c).sort().join() === KEYS.join() &&
        ['accountsOrigin', 'accountsAudience', 'serviceAudience', 'cloudUrl', 'receiverAudience'].every(
            (k) => typeof c[k] === 'string' && HTTPS.test(c[k]),
        ) &&
        !c.accountsOrigin.endsWith('/') &&
        !c.cloudUrl.endsWith('/') &&
        typeof c.clientId === 'string' &&
        /^[a-z0-9-]{3,80}$/.test(c.clientId) &&
        SA.test(c.accountsServiceIdentity) &&
        Array.isArray(c.cloudCallers) &&
        c.cloudCallers.length > 0 &&
        c.cloudCallers.every((e) => typeof e === 'string' && SA.test(e));
    if (!ok) throw new Error('invalid_cave_pos_config');
    return { ...c, local: false, projectId: env.GCLOUD_PROJECT || 'cave-pos', localIdentity: '' };
}

/** The emulator pair: local Accounts on 5020, Cloud on its own emulator port; fixed headers instead of Google ID tokens. */
function localConfig(env) {
    return {
        local: true,
        projectId: env.GCLOUD_PROJECT || 'demo-cave-pos',
        accountsOrigin: env.CAVE_ACCOUNTS_LOCAL_API || 'http://127.0.0.1:5020/demo-cave-accounts/us-central1/api',
        clientId: 'local-cave-pos',
        accountsServiceIdentity: 'local-only',
        accountsAudience: 'local-only',
        serviceAudience: 'local-only',
        cloudUrl: env.CAVE_CLOUD_LOCAL_URL || 'http://127.0.0.1:4320',
        cloudCallers: ['local-only'],
        receiverAudience: 'local-only',
        localIdentity: 'local-cave-pos-bridge',
    };
}

module.exports = { readConfig };
