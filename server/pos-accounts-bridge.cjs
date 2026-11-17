'use strict';
const { isDeepStrictEqual } = require('node:util');
const { PROJECT_ID, CLIENT_ID, createPosNativeHandler } = require('./pos-native-handler.cjs');
const uid = value => typeof value === 'string' && /^[A-Za-z0-9:_-]{1,128}$/.test(value);
const sid = value => typeof value === 'string' && /^[A-Za-z0-9_-]{43}$/.test(value);
const deny = () => { throw Error('pos_admission_unavailable'); };

/** Source-only composition, based on Accounts 912a1ff ProductBridge and required
 * product admission, with atomic replay protection retained from Shops bridge.
 * No provisioning or profile writes. Dependencies must be POS-project bound.
 * Never pass credentials, store, backchannel, or enabled from a request.
 */
function createPosAccountsBridge({ enabled = false, projectId, auth, store,
  backchannel, now = () => Date.now() } = {}) {
  const ready = () => {
    if (!enabled || projectId !== PROJECT_ID || !auth || !store || !backchannel) deny();
  };
  async function nativeExchange(input) {
    ready();
    if (input.clientId !== CLIENT_ID) deny();
    const grant = structuredClone(await backchannel.post('/broker/redeem', {
      clientId: CLIENT_ID, code: input.code, verifier: input.verifier,
      redirectUri: input.redirectUri,
    }));
    let last = -1;
    const tick = () => { const value=now(); if(!Number.isSafeInteger(value)||value<0||value<last||value>=grant.expiresAt)deny();last=value;return value; };
    if (!grant || grant.projectId !== PROJECT_ID || !uid(grant.productUid) ||
        !uid(grant.centralUid) || !sid(grant.sessionId) || !sid(grant.centralSessionId) ||
        !Number.isSafeInteger(grant.epoch) || grant.epoch < 0 ||
        !Number.isSafeInteger(grant.authTime) || grant.authTime < 0 ||
        !Number.isSafeInteger(grant.expiresAt) || grant.expiresAt <= 0 ||
        typeof grant.mfa !== 'boolean') deny();
    const time = tick();
    const user = await auth.getUser(grant.productUid);
    tick();
    if (!user || user.uid !== grant.productUid || user.disabled) deny();
    const sessionPath = `caveSessions/${grant.sessionId}`;
    let reserved;
    try {
    await store.atomic(async tx => {
      tick();
      const [admission, previous] = await Promise.all([
        tx.get(`accountAdmission/${grant.productUid}`), tx.get(sessionPath),
      ]);
      tick();
      if (!admission || admission.state !== 'central-managed' ||
          admission.centralUid !== grant.centralUid || admission.epoch !== grant.epoch || previous) deny();
      reserved = {
        productUid: grant.productUid, centralUid: grant.centralUid,
        centralSessionId: grant.centralSessionId, brokerClientId: CLIENT_ID,
        epoch: grant.epoch, authTime: grant.authTime, mfa: grant.mfa,
        createdAt: tick(), expiresAt: time + 3600000, revokedAt: null,
      };
      tx.set(sessionPath, reserved);
    });
    tick();
    const current = async () => {
      tick();
      const u = await auth.getUser(grant.productUid);
      tick();
      if (!u || u.uid !== grant.productUid || u.disabled) deny();
      await store.atomic(async tx => {
        const [a, r] = await Promise.all([
          tx.get(`accountAdmission/${grant.productUid}`), tx.get(sessionPath),
        ]);
        tick();
        if (!a || a.state !== 'central-managed' || a.centralUid !== grant.centralUid ||
            a.epoch !== grant.epoch || !isDeepStrictEqual(r, reserved)) deny();
      });
      tick();
    };
    await current();
      const customToken = await auth.createCustomToken(grant.productUid,
        { cave_sid: grant.sessionId, cave_epoch: grant.epoch });
      tick();await current();tick();
      return { customToken, productUid: grant.productUid };
    } catch (_) {
      // Keep the consumed session as a tombstone. Never reopen it for retries.
      await store.atomic(async tx => {
        const session = await tx.get(sessionPath);
        const cleanupTime = now();
        if (reserved && isDeepStrictEqual(session, reserved)) tx.set(sessionPath, { ...session, revokedAt: Math.max(last, Number.isSafeInteger(cleanupTime) ? cleanupTime : last) });
      });
      deny();
    }
  }
  async function admitted(bearer) {
    ready();
    const token = await auth.verifyIdToken(bearer, true);
    if (!token || token.aud !== PROJECT_ID ||
        token.iss !== `https://securetoken.google.com/${PROJECT_ID}` ||
        token.firebase?.sign_in_provider !== 'custom' || !uid(token.uid) ||
        !sid(token.cave_sid) || !Number.isSafeInteger(token.cave_epoch) || token.cave_epoch < 0 ||
        !Number.isSafeInteger(token.exp) || token.exp * 1000 <= now()) deny();
    return token;
  }
  async function sessionLease(bearer) {
    const token = await admitted(bearer);
    const lease=await store.atomic(async tx => {
      const [admission, session] = await Promise.all([
        tx.get(`accountAdmission/${token.uid}`), tx.get(`caveSessions/${token.cave_sid}`),
      ]);
      const time = now();
      if (!admission || admission.state !== 'central-managed' || !session ||
          session.productUid !== token.uid || session.centralUid !== admission.centralUid ||
          session.brokerClientId !== CLIENT_ID || session.epoch !== admission.epoch ||
          token.cave_epoch !== admission.epoch || session.revokedAt !== null ||
          !Number.isSafeInteger(session.expiresAt) || session.expiresAt <= time) deny();
      return { projectId: PROJECT_ID, productUid: token.uid,
        expiresAt: Math.min(session.expiresAt, token.exp * 1000) };
    });
    const returnedAt = now();
    if(!Number.isSafeInteger(returnedAt)||lease.expiresAt<=returnedAt)deny();
    return lease;
  }
  async function logout(bearer) {
    const token = await admitted(bearer);
    await store.atomic(async tx => {
      const path = `caveSessions/${token.cave_sid}`;
      const session = await tx.get(path);
      if (!session) return;
      if (session.productUid !== token.uid || session.brokerClientId !== CLIENT_ID) deny();
      if (session.revokedAt === null) tx.set(path, { ...session, revokedAt: now() });
    });
    return { ok: true };
  }
  return Object.freeze({ projectId: PROJECT_ID, clientId: CLIENT_ID,
    nativeExchange, sessionLease, logout });
}
function composePosNativeHandler(options = {}) {
  const bridge = createPosAccountsBridge(options);
  return createPosNativeHandler({ enabled: options.enabled,
    productOrigin: options.productOrigin, bridge,
    sessionLease: bridge.sessionLease, logout: bridge.logout, rateLimit: options.rateLimit });
}
module.exports = { createPosAccountsBridge, composePosNativeHandler };
