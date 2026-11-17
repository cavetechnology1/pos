'use strict';
const { PROJECT_ID } = require('./pos-native-handler.cjs');
const FREE = Object.freeze({ planId: 'free_offline', onlinePlan: false, features: Object.freeze([]) });

/** Plans-only resolution foundation. Catalog and signature verifier are trusted
 * dependencies, not request data. Scope must come from verified installation /
 * membership authorization, never caller-selected organization/register IDs. No price, billing provider, add-on, signing key
 * or paid feature is defined here. Free offline business functions remain owned
 * by the local app; these features are optional verified plan capabilities only.
 */
async function resolvePosPlan({ enabled = false, signedEntitlement, scope,
  catalog, verifySignedEntitlement, now = Date.now(), clock = Date.now, assertCurrent = async () => {} } = {}) {
  if (!Number.isSafeInteger(now) || now < 0 || !enabled || typeof signedEntitlement !== 'string' || !signedEntitlement ||
      typeof verifySignedEntitlement !== 'function' || !(catalog instanceof Map) ||
      !scope || !['organizationId','branchId','registerId'].every(k=>
        typeof scope[k] === 'string' && /^[A-Za-z0-9:_-]{1,128}$/.test(scope[k]))) return FREE;
  try {
    // Signature/key trust and revocation checking belong to this injected verifier.
    const claim = structuredClone(await verifySignedEntitlement(signedEntitlement));
    await assertCurrent();
    const current=clock();
    if(!Number.isSafeInteger(current)||current<now)return FREE;
    if (!claim || claim.projectId !== PROJECT_ID || claim.kind !== 'pos-plan' ||
        Object.hasOwn(claim, 'addons') || Object.hasOwn(claim, 'addOns') ||
        !['organizationId','branchId','registerId'].every(k=>claim[k]===scope[k]) ||
        !Number.isSafeInteger(claim.validFrom) || !Number.isSafeInteger(claim.expiresAt) ||
        claim.validFrom > current || claim.expiresAt <= current || claim.expiresAt <= claim.validFrom ||
        typeof claim.planId !== 'string' || claim.planId === FREE.planId) return FREE;
    const plan = catalog.get(claim.planId);
    if (!plan || plan.enabled !== true || !Array.isArray(plan.features) ||
        !plan.features.every(f=>typeof f==='string' && /^[A-Z0-9_]{1,64}$/.test(f)) ||
        Object.hasOwn(plan, 'addons') || Object.hasOwn(plan, 'addOns')) return FREE;
    // Never take feature grants, prices or role assignments from client claims.
    return Object.freeze({ planId: claim.planId, onlinePlan: true,
      features: Object.freeze([...new Set(plan.features)]) });
  } catch (_) { return FREE; }
}
module.exports = { resolvePosPlan };
