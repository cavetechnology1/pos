'use strict';
// Adapted from Accounts 912a1ff adapters/web/deletion-access.ts.
const { createHash } = require('node:crypto');
const { isDeepStrictEqual } = require('node:util');
const { PROJECT_ID } = require('./pos-native-handler.cjs');
const validUid = x => typeof x === 'string' && /^[A-Za-z0-9:_-]{1,128}$/.test(x);
const deny = () => { throw Error('deletion_access_review_required'); };
async function retirePosAccess(store, input) {
  if (!input || Object.keys(input).sort().join(',') !== 'centralUid,operationId,priorEpoch,productUid,targetEpoch' ||
      !validUid(input.centralUid) || !validUid(input.productUid) ||
      typeof input.operationId !== 'string' || !/^[A-Za-z0-9_-]{43}$/.test(input.operationId) ||
      !Number.isSafeInteger(input.priorEpoch) || input.priorEpoch < 0 ||
      !Number.isSafeInteger(input.targetEpoch) || input.targetEpoch !== input.priorEpoch + 1) deny();
  const receipt = {version:1,...input,closed:true};
  const hash = createHash('sha256').update(JSON.stringify([
    input.centralUid,input.productUid,input.operationId])).digest('base64url');
  const path = `deletionAccessReceipts/${hash}`;
  return store.atomic(async tx=>{
    const [rollout,policy,prior]=await Promise.all([
      tx.get('caveAuthPolicy/rollout'),tx.get(`accountAdmission/${input.productUid}`),tx.get(path)]);
    if (!rollout || !['pilot','required'].includes(rollout.mode) || !policy ||
        policy.centralUid!==input.centralUid || !Number.isSafeInteger(policy.epoch) || policy.epoch<0) deny();
    if (prior != null) {
      if (!isDeepStrictEqual(prior,receipt) || policy.epoch!==input.targetEpoch ||
          policy.state!=='revoking' || policy.legacyUntil!==0 ||
          policy.deletionAccessOperationId!==input.operationId) deny();
      return receipt;
    }
    if (!['central-managed','revoking'].includes(policy.state) ||
        policy.epoch>input.priorEpoch || policy.deletionAccessOperationId!==undefined) deny();
    tx.set(`accountAdmission/${input.productUid}`, {...policy,state:'revoking',epoch:input.targetEpoch,
      legacyUntil:0,deletionAccessOperationId:input.operationId});
    tx.set(path,receipt);return receipt;
  });
}
/** Service-only ingress. Caller verifier must use the real pinned workload
 * identity + exact audience; no email/header matching or browser token fallback.
 * No server listener or real verifier is configured in this source increment.
 */
function createPosRetirementHandler({enabled=false,projectId,store,verifyCentralCaller,
  centralServiceIdentity,serviceAudience,rateLimit}={}) {
  return async request=>{
    const answer=(status,body)=>({status,headers:{'Cache-Control':'no-store'},body});
    const fail=()=>answer(503,{error:{code:'pos_retirement_unavailable'}});
    if (!enabled || projectId!==PROJECT_ID || !store || typeof verifyCentralCaller!=='function' ||
        typeof rateLimit!=='function' || !centralServiceIdentity || !serviceAudience) return fail();
    try {
      if (request.method!=='POST' || request.action!=='retire-access' ||
          !/^application\/json(?:;|$)/i.test(request.headers?.['content-type']||'') ||
          !/^Bearer \S+$/.test(request.headers?.authorization||'') ||
          Buffer.byteLength(JSON.stringify(request.body??{}))>16384) return fail();
      const caller=await verifyCentralCaller(request.headers.authorization.slice(7));
      if (!caller || caller.identity!==centralServiceIdentity || caller.audience!==serviceAudience) return fail();
      await rateLimit(centralServiceIdentity);
      return answer(200,await retirePosAccess(store,request.body));
    } catch (_) {return fail();}
  };
}
module.exports={createPosRetirementHandler};
