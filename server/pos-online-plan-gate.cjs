'use strict';
const { isDeepStrictEqual } = require('node:util');
const { PROJECT_ID } = require('./pos-native-handler.cjs');
const { resolvePosPlan } = require('./pos-plan-entitlements.cjs');
/** Online-only gate. Never blocks free local sales. No request-supplied plan,
 * catalog, membership or scope is accepted. All online failures fall back free.
 */
function createPosOnlinePlanGate({enabled=false,bridge,authorizeInstallation,
  catalog,verifySignedEntitlement,now=()=>Date.now()}={}) {
  return async ({bearer,installationId,signedEntitlement}={})=>{
    const free=()=>resolvePosPlan();
    if (!enabled || bridge?.projectId!==PROJECT_ID ||
        typeof bridge.sessionLease!=='function' || typeof authorizeInstallation!=='function' ||
        typeof bearer!=='string' || !bearer || typeof installationId!=='string' ||
        !/^[A-Za-z0-9:_-]{1,128}$/.test(installationId)) return free();
    try {
      let last=-1;const tick=()=>{const n=now();if(!Number.isSafeInteger(n)||n<0||n<last)throw Error('clock');last=n;return n;};
      const checkLease=l=>{if(!l||l.projectId!==PROJECT_ID||typeof l.productUid!=='string'||!Number.isSafeInteger(l.expiresAt)||l.expiresAt<=tick())throw Error('lease');};
      const lease=await bridge.sessionLease(bearer);checkLease(lease);
      const scope=await authorizeInstallation({productUid:lease.productUid,installationId});checkLease(lease);
      if (!scope) return free();
      const frozen=structuredClone(scope);
      return await resolvePosPlan({enabled:true,signedEntitlement,scope:frozen,catalog,verifySignedEntitlement,now:tick(),clock:tick,assertCurrent:async()=>{
        checkLease(lease);const current=await bridge.sessionLease(bearer);checkLease(current);if(current.productUid!==lease.productUid)throw Error('changed');
        const currentScope=await authorizeInstallation({productUid:current.productUid,installationId});checkLease(lease);checkLease(current);
        if(!isDeepStrictEqual(currentScope,frozen))throw Error('scope');
      }});
    } catch (_) {return free();}
  };
}
module.exports={createPosOnlinePlanGate};
