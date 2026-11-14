'use strict';
const {createHash}=require('node:crypto');const {PROJECT_ID}=require('./pos-native-handler.cjs');
const id=x=>typeof x==='string'&&/^[A-Za-z0-9:_-]{1,128}$/.test(x);
const active=x=>x&&x.projectId===PROJECT_ID&&x.state==='active'&&x.revokedAt===null;
const deny=()=>{throw Error('pos_approval_creation_denied');};
/** Default-off operator tooling port, NOT an HTTP/admin UI. Explicit server-owned
 * approval-authority records are independent from shop staff and SaaS operators.
 * catalog must come from createPosPlanCatalog; validateWindow is a trusted,
 * side-effect-free bounded validity policy, never supplied by a request.
 * No role provisioning, pricing/payment proof, grant issuance or deletion here.
 */
function createPosApprovalCreator({enabled=false,projectId,store,catalog,verifyApprover,validateWindow,now=()=>Date.now()}={}){
 return async request=>{
  if(!enabled||projectId!==PROJECT_ID||store?.projectId!==PROJECT_ID||typeof store.atomic!=='function'||
   !(catalog instanceof Map)||typeof verifyApprover!=='function'||typeof validateWindow!=='function'||typeof now!=='function'||!request||
   typeof request.assertion!=='string'||!request.assertion||request.assertion.length>32768)deny();
  const fields=['operationId','operatorUid','organizationId','branchId','registerId','installationId','planId','action','validFrom','expiresAt','approvalExpiresAt'];
  const c=Object.freeze(Object.fromEntries(fields.map(k=>[k,request[k]])));
  if(!fields.slice(0,7).every(k=>id(c[k]))||!['issue','renew'].includes(c.action)||
   !['validFrom','expiresAt','approvalExpiresAt'].every(k=>Number.isSafeInteger(c[k])&&c[k]>=0)||c.expiresAt<=c.validFrom||c.planId==='free_offline'||catalog.get(c.planId)?.enabled!==true||
   Object.hasOwn(request,'addons')||Object.hasOwn(request,'addOns'))deny();
  const identity=await verifyApprover(request.assertion);
  if(identity?.projectId!==PROJECT_ID||!id(identity.uid)||!Number.isSafeInteger(identity.expiresAt))deny();
  const uid=identity.uid,identityExpiry=identity.expiresAt;
  const fingerprint=createHash('sha256').update(JSON.stringify([uid,c])).digest('hex');
  return store.atomic(async tx=>{
   const authority=await tx.get(`posSaasApprovers/${uid}`);
   const operator=await tx.get(`posSaasOperators/${c.operatorUid}`);
   const org=await tx.get(`posOrganizations/${c.organizationId}`);
   const branch=await tx.get(`posBranches/${c.branchId}`);
   const register=await tx.get(`posRegisters/${c.registerId}`);
   const installation=await tx.get(`posInstallations/${c.installationId}`);
   const old=await tx.get(`posSaasApprovals/${c.operationId}`);
   const audit=await tx.get(`posSaasApprovalAudit/${c.operationId}`);
   const time=now();
   if(!Number.isSafeInteger(time)||time<0||identityExpiry<=time||c.approvalExpiresAt<=time||c.expiresAt<=time||
    ![authority,operator,org,branch,register,installation].every(active)||authority.uid!==uid||operator.uid!==c.operatorUid||
    !Array.isArray(authority.organizationIds)||!authority.organizationIds.includes(c.organizationId)||
    !Array.isArray(authority.actions)||!authority.actions.includes('create-approval')||
    !Array.isArray(operator.organizationIds)||!operator.organizationIds.includes(c.organizationId)||!Array.isArray(operator.actions)||!operator.actions.includes(c.action)||
    org.organizationId!==c.organizationId||branch.branchId!==c.branchId||branch.organizationId!==c.organizationId||
    register.registerId!==c.registerId||register.organizationId!==c.organizationId||register.branchId!==c.branchId||register.installationId!==c.installationId||
    installation.installationId!==c.installationId||!['organizationId','branchId','registerId'].every(k=>installation[k]===c[k]))deny();
   if(await validateWindow(c,time)!==true)deny();
   if(old||audit){
    if(!old||!audit||!active(old)||audit.projectId!==PROJECT_ID||audit.fingerprint!==fingerprint||audit.actorUid!==uid||audit.operationId!==c.operationId||audit.auditAction!=='create-approval'||!Number.isSafeInteger(audit.createdAt)||audit.createdAt<0||!fields.every(k=>old[k]===c[k]&&audit[k]===c[k]))deny();
    return Object.freeze({operationId:c.operationId,replayed:true});
   }
   tx.create(`posSaasApprovals/${c.operationId}`,{...c,projectId:PROJECT_ID,state:'active',revokedAt:null});
   tx.create(`posSaasApprovalAudit/${c.operationId}`,{projectId:PROJECT_ID,...c,actorUid:uid,auditAction:'create-approval',fingerprint,createdAt:time});
   return Object.freeze({operationId:c.operationId,replayed:false});
  });
 };
}
module.exports={createPosApprovalCreator};
