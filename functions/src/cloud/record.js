'use strict';

/**
 * The plan record Cave Cloud pushes for a POS store (cave-cloud
 * src/core/domain/entitlement.ts). The backend keeps the newest one per store
 * in `storePlans/{storeId}`; the desktop app verifies the signed token itself
 * with the public keys it ships with, so the backend never needs them.
 */
const REF = /^[A-Za-z0-9_-]{1,80}$/;
const STATUS = ['free', 'trial', 'active', 'ending', 'grace'];
const TOKEN = /^[A-Za-z0-9_-]{20,16000}\.[A-Za-z0-9_-]{20,200}$/;
const isObj = (v) => v && typeof v === 'object' && !Array.isArray(v);
const num = (v) => v === null || (Number.isSafeInteger(v) && v >= 0);

function validRecord(r) {
    return (
        isObj(r) &&
        r.v === 1 &&
        r.iss === 'cloud.cave.technology' &&
        r.product === 'pos' &&
        typeof r.business === 'string' &&
        typeof r.productRef === 'string' &&
        REF.test(r.productRef) &&
        r.business === `pos_${r.productRef}` &&
        typeof r.plan === 'string' &&
        STATUS.includes(r.status) &&
        Array.isArray(r.features) &&
        r.features.every((f) => typeof f === 'string') &&
        isObj(r.limits) &&
        Object.values(r.limits).every(num) &&
        num(r.validUntil) &&
        num(r.offlineUntil) &&
        Number.isSafeInteger(r.generation) &&
        Number.isSafeInteger(r.issuedAt)
    );
}

/** Body of Cloud's push: { product, businessId, ref, record, token, generation }. Throws 'invalid_request'. */
function validatePush(body) {
    if (
        !isObj(body) ||
        Object.keys(body).sort().join() !== 'businessId,generation,product,record,ref,token' ||
        body.product !== 'pos' ||
        typeof body.ref !== 'string' ||
        !REF.test(body.ref) ||
        body.businessId !== `pos_${body.ref}` ||
        !validRecord(body.record) ||
        body.record.productRef !== body.ref ||
        body.record.generation !== body.generation ||
        !(body.token === null || (typeof body.token === 'string' && TOKEN.test(body.token)))
    )
        throw new Error('invalid_request');
    return body;
}

/** Newer generation wins; the same generation is replaced only by a later issue (a fresh offline window). */
function shouldReplace(existing, next) {
    if (!existing) return true;
    if (next.generation !== existing.generation) return next.generation > existing.generation;
    return next.record.issuedAt > existing.record.issuedAt;
}

module.exports = { validatePush, validRecord, shouldReplace };
