'use strict';
const { createHash, randomBytes, timingSafeEqual } = require('node:crypto');

/** An expected refusal: `code` goes to the client, `status` is the HTTP status. */
class Fault extends Error {
    constructor(code, status = 400) {
        super(code);
        this.code = code;
        this.status = status;
    }
}

const nonce = () => randomBytes(32).toString('base64url');
const digest = (value) => createHash('sha256').update(value).digest('base64url');
const safeEqual = (a, b) => {
    const left = Buffer.from(String(a));
    const right = Buffer.from(String(b));
    return left.length === right.length && timingSafeEqual(left, right);
};

/** Fixed-window counter per scope and key, inside a transaction so parallel calls cannot slip past it. */
async function rateLimit(store, scope, key, limit, windowMs, now = Date.now()) {
    const path = `caveRateLimits/${digest(`${scope}:${key}:${Math.floor(now / windowMs)}`)}`;
    await store.atomic(async (tx) => {
        const current = await tx.get(path);
        if ((current?.count ?? 0) >= limit) throw new Fault('too_many_requests', 429);
        tx.set(path, { count: (current?.count ?? 0) + 1, expiresAt: new Date(now + windowMs * 2) });
    });
}

module.exports = { Fault, nonce, digest, safeEqual, rateLimit };
