'use strict';

/**
 * HTTP client for the Cave Cloud core product API (`/v2/products/pos/...`,
 * cave-cloud docs/cloud-core.md). Server to server with this backend's Google
 * ID token (audience: the Cloud core URL). The only place POS knows how Cloud
 * is reached.
 *
 * Returns `request(method, path, body?) -> { status, body }`; never throws on a
 * non-2xx answer (the caller maps Cloud's error codes) and throws
 * 'cloud_unavailable' when Cloud cannot be reached.
 */
function createCloudClient({ config, fetchImpl = globalThis.fetch, idToken, timeoutMs = 10000 }) {
    let token = idToken;
    if (!token && !config.local) {
        const { GoogleAuth } = require('google-auth-library');
        const auth = new GoogleAuth();
        token = async () => (await auth.getIdTokenClient(config.cloudUrl)).idTokenProvider.fetchIdToken(config.cloudUrl);
    }
    return async (method, path, body) => {
        if (!/^\/v2\/products\/pos\/[A-Za-z0-9_/?=&.%-]*$/.test(path)) throw new Error('invalid_path');
        const headers = body === undefined ? {} : { 'content-type': 'application/json' };
        if (token) headers.authorization = `Bearer ${await token()}`;
        let res;
        try {
            res = await fetchImpl(config.cloudUrl + path, {
                method,
                redirect: 'error',
                headers,
                body: body === undefined ? undefined : JSON.stringify(body),
                signal: AbortSignal.timeout(timeoutMs),
            });
        } catch {
            throw new Error('cloud_unavailable');
        }
        let json = null;
        try {
            json = await res.json();
        } catch {
            json = null;
        }
        return { status: res.status, body: json };
    };
}

module.exports = { createCloudClient };
