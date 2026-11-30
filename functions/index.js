'use strict';
/**
 * Cave POS backend (Firebase project cave-pos). Default off: without
 * CAVE_POS_CONFIG every endpoint answers 503 and the till keeps working
 * offline. Runtime service account: cave-pos-runtime@cave-pos.iam.gserviceaccount.com
 * (Cave Cloud's `callers` entry for POS; it also signs the ID tokens Accounts verifies).
 *
 *   api               HTTPS  /api/auth/cave/*  and  /api/v1/stores/*   (src/http.js)
 *   cloudEntitlements HTTPS  Cave Cloud pushes plan records here
 *   posDaily          daily  Cloud's daily run + register stores Cloud missed
 */
const { onRequest } = require('firebase-functions/v2/https');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { readConfig } = require('./src/config');
const { FirestoreStore } = require('./src/store');
const { CaveAccounts } = require('./src/accounts/gateway');
const { createBackchannel } = require('./src/accounts/backchannel');
const { createCloudClient } = require('./src/cloud/client');
const { StoreService } = require('./src/stores');
const { createApiHandler, createReceiverHandler } = require('./src/http');

const RUNTIME = 'cave-pos-runtime@cave-pos.iam.gserviceaccount.com';
const options = { region: 'us-central1', serviceAccount: RUNTIME, maxInstances: 5 };

let deps;
function dependencies() {
    if (deps !== undefined) return deps;
    const config = readConfig();
    if (!config) return (deps = {});
    const { initializeApp, getApps } = require('firebase-admin/app');
    const { getFirestore } = require('firebase-admin/firestore');
    const { getAuth } = require('firebase-admin/auth');
    const app = getApps()[0] || initializeApp();
    const store = new FirestoreStore(getFirestore(app));
    const accounts = new CaveAccounts({ config, store, auth: getAuth(app), backchannel: createBackchannel(config) });
    const stores = new StoreService({ store, cloud: createCloudClient({ config }) });
    return (deps = { config, store, accounts, stores });
}

exports.api = onRequest({ ...options, invoker: 'public', concurrency: 40, timeoutSeconds: 30 }, (req, res) =>
    createApiHandler(dependencies())(req, res),
);

exports.cloudEntitlements = onRequest({ ...options, invoker: 'public', concurrency: 20, timeoutSeconds: 30 }, (req, res) =>
    createReceiverHandler(dependencies())(req, res),
);

exports.posDaily = onSchedule(
    { ...options, schedule: 'every day 03:30', timeZone: 'Asia/Beirut', maxInstances: 1, timeoutSeconds: 540 },
    async () => {
        const d = dependencies();
        if (!d.stores) return;
        console.log('pos_daily', JSON.stringify(await d.stores.daily()));
    },
);
