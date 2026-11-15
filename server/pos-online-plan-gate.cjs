'use strict';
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
      const lease=await bridge.sessionLease(bearer);
      if (!lease || lease.projectId!==PROJECT_ID || typeof lease.productUid!=='string') return free();
      // Must check current membership and installation ownership server-side.
      const scope=await authorizeInstallation({productUid:lease.productUid,installationId});
      if (!scope) return free();
      return resolvePosPlan({enabled:true,signedEntitlement,scope,catalog,verifySignedEntitlement,now:now()});
    } catch (_) {return free();}
  };
}
module.exports={createPosOnlinePlanGate};
