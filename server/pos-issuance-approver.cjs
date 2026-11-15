'use strict';
const {PROJECT_ID}=require('./pos-native-handler.cjs');
const id=x=>typeof x==='string'&&/^[A-Za-z0-9:_-]{1,128}$/.test(x);
const millis=x=>Number.isSafeInteger(x)&&x>=0;
const active=x=>x&&x.projectId===PROJECT_ID&&x.state==='active'&&x.revokedAt===null;
const deny=()=>{throw Error('pos_approval_denied');};
/** Trusted source-only operator approval port, disabled by default.
 * verifyOperator must authenticate freshly and validate issuer/audience/revocation;
 * callers cannot substitute its result. It returns POS uid and expiry in millis.
 * Approval records are backend-owned, immutable per operation, with exact target
 * scope/window previously qualified by the approval-creation workflow. This reader
 * neither provisions membership nor infers authority from local staff/owner roles.
 */
function createPosIssuanceApprover({enabled=false,projectId,store,verifyOperator,now=()=>Date.now()}={}){
 const approve=async (command,transactionReader)=>{
  if(!enabled||projectId!==PROJECT_ID||store?.projectId!==PROJECT_ID||typeof store.readSnapshot!=='function'||
    typeof verifyOperator!=='function'||typeof now!=='function'||!command||typeof command!=='object'||
    !id(command.operationId)||typeof command.assertion!=='string'||!command.assertion||command.assertion.length>32768)deny();
  const operationId=command.operationId;
  const identity=await verifyOperator(command.assertion);
  if(!identity||identity.projectId!==PROJECT_ID||!id(identity.uid)||!millis(identity.expiresAt))deny();
  const uid=identity.uid,identityExpiry=identity.expiresAt;
  const check=async tx=>{
   if(typeof tx?.get!=='function')deny();
   const operator=await tx.get(`posSaasOperators/${uid}`);
   const approval=await tx.get(`posSaasApprovals/${operationId}`);
   const time=now();
   if(!millis(time)||identityExpiry<=time||!active(operator)||operator.uid!==uid||
     !Array.isArray(operator.actions)||!operator.actions.every(x=>x==='issue'||x==='renew')||
     !Array.isArray(operator.organizationIds)||!operator.organizationIds.every(id)||
     !active(approval)||approval.operationId!==operationId||approval.operatorUid!==uid||
     !['issue','renew'].includes(approval.action)||!operator.actions.includes(approval.action)||
     !['organizationId','branchId','registerId','planId'].every(k=>id(approval[k]))||
     !operator.organizationIds.includes(approval.organizationId)||approval.planId==='free_offline'||
     Object.hasOwn(approval,'addons')||Object.hasOwn(approval,'addOns')||
     !millis(approval.validFrom)||!millis(approval.expiresAt)||approval.expiresAt<=approval.validFrom||approval.expiresAt<=time||
     !millis(approval.approvalExpiresAt)||approval.approvalExpiresAt<=time)deny();
   return Object.freeze(Object.fromEntries(['projectId','operationId','organizationId','branchId','registerId','planId','validFrom','expiresAt'].map(k=>[k,approval[k]])));
  };
  return transactionReader ? check(transactionReader) : store.readSnapshot(check);
 };
 const initial=command=>approve(command);
 initial.withinTransaction=(command,reader)=>approve(command,reader);
 return Object.freeze(initial);
}
module.exports={createPosIssuanceApprover};
