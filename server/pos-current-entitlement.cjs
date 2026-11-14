'use strict';
const { PROJECT_ID } = require('./pos-native-handler.cjs');
const validId = x => typeof x === 'string' && /^[A-Za-z0-9:_-]{1,128}$/.test(x);
const FIELDS = ['entitlementId','revision','projectId','kind','planId',
  'organizationId','branchId','registerId','validFrom','expiresAt'];
/** Fresh server-state predicate for createPosEntitlementVerifier, not a signature
 * verifier itself. Call after signature verification. Store must be trusted,
 * coherent and backend-owned; no writes, renewal, payments or local staff access.
 * Supersession requires updating the same stable entitlement record/revision;
 * this reader does not provision or enforce one entitlement ID per register.
 */
function createPosCurrentEntitlementPredicate({enabled=false,projectId,store,now=()=>Date.now()}={}) {
  return async claim => {
    if (!enabled || projectId !== PROJECT_ID || store?.projectId !== PROJECT_ID ||
        typeof store.readSnapshot !== 'function' || typeof now !== 'function' ||
        !claim || typeof claim !== 'object' || Array.isArray(claim) ||
        claim.projectId !== PROJECT_ID || claim.kind !== 'pos-plan' ||
        !['entitlementId','planId','organizationId','branchId','registerId'].every(k=>validId(claim[k])) ||
        claim.planId === 'free_offline' || Object.hasOwn(claim,'addons') || Object.hasOwn(claim,'addOns') ||
        !Number.isSafeInteger(claim.revision) || claim.revision < 1 ||
        !Number.isSafeInteger(claim.validFrom) || claim.validFrom < 0 ||
        !Number.isSafeInteger(claim.expiresAt) || claim.expiresAt <= claim.validFrom) return false;
    // Snapshot all comparison values before awaiting a dependency.
    const expected = Object.fromEntries(FIELDS.map(k=>[k,claim[k]]));
    try {
      return await store.readSnapshot(async reader => {
        if (typeof reader?.get !== 'function') return false;
        const row = await reader.get(`posEntitlements/${expected.entitlementId}`);
        const time = now();
        return Number.isSafeInteger(time) && time >= 0 &&
          expected.validFrom <= time && time < expected.expiresAt &&
          !!row && row.state === 'active' && row.revokedAt === null &&
          !Object.hasOwn(row,'addons') && !Object.hasOwn(row,'addOns') &&
          FIELDS.every(k=>row[k] === expected[k]);
      }) === true;
    } catch (_) { return false; }
  };
}
module.exports={createPosCurrentEntitlementPredicate};
