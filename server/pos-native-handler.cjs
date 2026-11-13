'use strict';
const PROJECT_ID = 'cave-pos';
const CLIENT_ID = 'cave-pos-independent-desktop';

/** Source-only transport boundary. No listener, Admin SDK, credentials or
 * deployment. Inject the reviewed Accounts ProductBridge, POS admission lease
 * verifier and rate limiter. This module cannot mint or verify tokens itself.
 */
function createPosNativeHandler({ enabled = false, productOrigin, bridge,
  sessionLease, logout, rateLimit } = {}) {
  let validOrigin = false;
  try {
    const origin = new URL(productOrigin);
    validOrigin = origin.protocol === 'https:' && !!origin.hostname &&
      origin.origin === productOrigin && !origin.username && !origin.password &&
      !origin.hostname.endsWith('.') &&
      origin.hostname !== 'shops.cave.technology' &&
      !origin.hostname.endsWith('.shops.cave.technology') &&
      !['cave-shops.web.app', 'cave-shops.firebaseapp.com'].includes(origin.hostname);
  } catch (_) { /* Fail closed before any injected dependency is called. */ }
  const response = (status, body) => ({ status, headers: {
    'Cache-Control': 'no-store', 'Referrer-Policy': 'no-referrer',
    'X-Content-Type-Options': 'nosniff',
  }, body });
  return async request => {
    const fail = (status, code) => response(status, { error: { code } });
    if (!enabled) return fail(503, 'pos_online_not_available');
    // These dependencies must be supplied from trusted server composition.
    if (!bridge || typeof bridge.nativeExchange !== 'function' ||
        typeof sessionLease !== 'function' || typeof rateLimit !== 'function' ||
        !validOrigin || bridge.projectId !== PROJECT_ID || bridge.clientId !== CLIENT_ID) {
      return fail(503, 'pos_online_not_available');
    }
    try {
      const headers = request.headers || {};
      if (request.method !== 'POST' || headers['x-cave-request'] !== '1' ||
          !/^application\/json(?:;|$)/i.test(headers['content-type'] || '')) {
        return fail(400, 'invalid_request');
      }
      if (headers.origin && headers.origin !== productOrigin) return fail(403, 'origin_not_allowed');
      const body = request.body;
      if (!body || typeof body !== 'object' || Array.isArray(body) ||
          Buffer.byteLength(JSON.stringify(body)) > 16384) return fail(400, 'invalid_request');
      // Transport caller supplies a trusted request key, not a body field.
      await rateLimit(request.rateLimitKey);
      if (request.action === 'native-exchange') {
        if (Object.keys(body).sort().join(',') !== 'clientId,code,redirectUri,verifier' ||
            body.clientId !== CLIENT_ID ||
            typeof body.code !== 'string' || !/^[A-Za-z0-9_-]{43}$/.test(body.code) ||
            typeof body.verifier !== 'string' || !/^[A-Za-z0-9._~-]{43,128}$/.test(body.verifier) ||
            typeof body.redirectUri !== 'string') return fail(400, 'invalid_request');
        const redirect = new URL(body.redirectUri);
        if (redirect.protocol !== 'http:' || redirect.hostname !== '127.0.0.1' ||
            !redirect.port || redirect.pathname !== '/cave/callback' ||
            redirect.username || redirect.password || redirect.search || redirect.hash) {
          return fail(400, 'invalid_redirect');
        }
        // The bridge redeems PKCE server-to-server and checks project, admission
        // epoch, source state and replay before minting a POS custom token.
        const grant = await bridge.nativeExchange(body);
        if (!grant || typeof grant.customToken !== 'string' || !grant.customToken ||
            typeof grant.productUid !== 'string' || !/^[A-Za-z0-9:_-]{1,128}$/.test(grant.productUid)) {
          return fail(503, 'pos_online_not_available');
        }
        return response(200, { customToken: grant.customToken, productUid: grant.productUid });
      }
      if (request.action === 'logout') {
        if (typeof logout !== 'function') return fail(503, 'pos_online_not_available');
        if (Object.keys(body).length !== 0 ||
            !/^Bearer \S+$/.test(headers.authorization || '')) return fail(401, 'sign_in_required');
        await logout(headers.authorization.slice(7));
        return response(200, { ok: true });
      }
      if (request.action === 'session') {
        if (Object.keys(body).length !== 0 ||
            !/^Bearer \S+$/.test(headers.authorization || '')) return fail(401, 'sign_in_required');
        const lease = await sessionLease(headers.authorization.slice(7));
        if (!lease || lease.projectId !== PROJECT_ID || typeof lease.productUid !== 'string' ||
            !lease.productUid || !Number.isSafeInteger(lease.expiresAt) ||
            lease.expiresAt <= Date.now() || lease.expiresAt > Date.now() + 3660000) {
          return fail(401, 'sign_in_required');
        }
        return response(200, { projectId: PROJECT_ID, productUid: lease.productUid, expiresAt: lease.expiresAt });
      }
      return fail(404, 'not_found');
    } catch (_) {
      // Never echo credentials, provider details, or tokens in failures.
      return fail(503, 'pos_online_not_available');
    }
  };
}
module.exports = { PROJECT_ID, CLIENT_ID, createPosNativeHandler };
