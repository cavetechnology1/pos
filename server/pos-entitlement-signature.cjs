'use strict';
const { createPublicKey, verify } = require('node:crypto');
/** Matches existing desktop two-segment RSA/SHA-256 license envelope. Uses only
 * pinned trusted public key, never a key/algorithm from token claims. No issuer,
 * private keys, key generation or deployment. Fresh revocation policy is required
 * for this server-side resolver; unavailable verification means free fallback.
 */
function createPosEntitlementVerifier({publicKey,verifyCurrentEntitlement}={}) {
  let key;
  try { key=createPublicKey(publicKey); } catch (_) { /* Fail closed on use. */ }
  return async token=>{
    const deny=()=>{throw Error('invalid_pos_entitlement');};
    if (!key || key.asymmetricKeyType!=='rsa' || key.asymmetricKeyDetails.modulusLength<2048 ||
        typeof verifyCurrentEntitlement!=='function' || typeof token!=='string' || token.length>32768) deny();
    const parts=token.split('.');
    if (parts.length!==2 || !parts.every(p=>/^[A-Za-z0-9_-]+$/.test(p))) deny();
    if (!verify('RSA-SHA256',Buffer.from(parts[0]),key,Buffer.from(parts[1],'base64url'))) deny();
    const claim=JSON.parse(Buffer.from(parts[0],'base64url').toString('utf8'));
    if (!claim || typeof claim!=='object' || Array.isArray(claim) ||
        await verifyCurrentEntitlement(claim)!==true) deny();
    return claim;
  };
}
module.exports={createPosEntitlementVerifier};
