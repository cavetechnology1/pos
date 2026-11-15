'use strict';
const {createHash}=require('node:crypto');
const {PROJECT_ID}=require('./pos-native-handler.cjs');
const ID=/^[A-Za-z0-9:_-]{1,128}$/;
const validId=x=>typeof x==='string'&&ID.test(x);
const deny=()=>{throw Error('pos_issuance_denied');};
const hash=value=>createHash('sha256').update(JSON.stringify(value)).digest('hex');
/** Source-only trusted operator service, not an HTTP/payment endpoint.
 * approveCommand MUST perform fresh service/operator authorization and derive
 * exact scope/plan/window/operationId from server-owned approval, not client roles.
 * revalidateApproval MUST read current approval/authority using the supplied
 * transaction before writes; repeat parameters must exactly match initial approval.
 * signClaim MUST be a side-effect-free local signer: transactions may retry.
 * No keys/SDK/listener/provisioning/automatic extension. Windows are explicit.
 * Store is injected, POS-only and must guarantee serializable atomic rollback.
 */
function createPosEntitlementIssuer({enabled=false,projectId,store,catalog,approveCommand,revalidateApproval,signClaim,now=()=>Date.now()}={}){
 return async command=>{
  if(!enabled||projectId!==PROJECT_ID||store?.projectId!==PROJECT_ID||typeof store.atomic!=='function'||
   !(catalog instanceof Map)||typeof approveCommand!=='function'||typeof revalidateApproval!=='function'||typeof signClaim!=='function'||typeof now!=='function')deny();
  const approval=await approveCommand(command);
  if(!approval||approval.projectId!==PROJECT_ID||
   !['operationId','organizationId','branchId','registerId','planId'].every(k=>validId(approval[k]))||
   approval.planId==='free_offline'||Object.hasOwn(approval,'addons')||Object.hasOwn(approval,'addOns')||
   !Number.isSafeInteger(approval.validFrom)||approval.validFrom<0||
   !Number.isSafeInteger(approval.expiresAt)||approval.expiresAt<=approval.validFrom)deny();
  const a=Object.freeze(Object.fromEntries(['operationId','organizationId','branchId','registerId','planId','validFrom','expiresAt'].map(k=>[k,approval[k]])));
  const plan=catalog.get(a.planId);
  if(!plan||plan.enabled!==true||!Array.isArray(plan.features)||!plan.features.every(f=>typeof f==='string'&&/^[A-Z0-9_]{1,64}$/.test(f))||Object.hasOwn(plan,'addons')||Object.hasOwn(plan,'addOns'))deny();
  const entitlementId=hash([PROJECT_ID,a.organizationId,a.branchId,a.registerId]);
  const fingerprint=hash(a),recordPath=`posEntitlements/${entitlementId}`,operationPath=`posEntitlementOperations/${a.operationId}`;
  return store.atomic(async tx=>{
   const currentApproval=await revalidateApproval(command,tx);
   if(!currentApproval||currentApproval.projectId!==PROJECT_ID||!Object.keys(a).every(k=>currentApproval[k]===a[k]))deny();
   const operation=await tx.get(operationPath);
   const previous=await tx.get(recordPath);
   const time=now();if(!Number.isSafeInteger(time)||time<0||a.expiresAt<=time)deny();
   if(operation){
    if(operation.projectId!==PROJECT_ID||operation.fingerprint!==fingerprint||operation.entitlementId!==entitlementId||
     !Number.isSafeInteger(operation.revision)||operation.revision<1||typeof operation.token!=='string')deny();
    // Never resurrect an older grant on retry after later renewal/revocation.
    if(!previous||previous.projectId!==PROJECT_ID||previous.kind!=='pos-plan'||previous.entitlementId!==entitlementId||
     !['organizationId','branchId','registerId','planId','validFrom','expiresAt'].every(k=>previous[k]===a[k])||
     previous.revision!==operation.revision||previous.state!=='active'||previous.revokedAt!==null)deny();
    return Object.freeze({entitlementId,revision:operation.revision,token:operation.token,replayed:true});
   }
   if(previous && (previous.projectId!==PROJECT_ID||previous.kind!=='pos-plan'||previous.entitlementId!==entitlementId||
    !['organizationId','branchId','registerId'].every(k=>previous[k]===a[k])||!Number.isSafeInteger(previous.revision)||previous.revision<1))deny();
   const revision=(previous?.revision??0)+1;if(!Number.isSafeInteger(revision))deny();
   const claim=Object.freeze({entitlementId,revision,projectId:PROJECT_ID,kind:'pos-plan',planId:a.planId,
    organizationId:a.organizationId,branchId:a.branchId,registerId:a.registerId,validFrom:a.validFrom,expiresAt:a.expiresAt});
   const token=await signClaim(claim);
   if(typeof token!=='string'||token.length>32768||!/^[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$/.test(token))deny();
   tx.set(recordPath,{...claim,state:'active',revokedAt:null});
   tx.set(operationPath,{projectId:PROJECT_ID,entitlementId,revision,fingerprint,token});
   return Object.freeze({entitlementId,revision,token,replayed:false});
  });
 };
}
module.exports={createPosEntitlementIssuer};
