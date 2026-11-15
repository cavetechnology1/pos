'use strict';
const {test}=require('node:test');const assert=require('node:assert/strict');
const {createPosApprovalCreator}=require('../pos-approval-creator.cjs');
function fixture(){
 const active={projectId:'cave-pos',state:'active',revokedAt:null};
 const scope={organizationId:'org',branchId:'branch',registerId:'reg',installationId:'device'};
 const rows=new Map([
 ['posSaasApprovers/admin',{...active,uid:'admin',organizationIds:['org'],actions:['create-approval']}],
 ['posSaasOperators/operator',{...active,uid:'operator',organizationIds:['org'],actions:['issue']}],
 ['posOrganizations/org',{...active,organizationId:'org'}],['posBranches/branch',{...active,organizationId:'org',branchId:'branch'}],
 ['posRegisters/reg',{...active,...scope}],['posInstallations/device',{...active,...scope}],['orders/keep',{total:5}]]);
 let chain=Promise.resolve();const store={projectId:'cave-pos',atomic:fn=>{const task=chain.then(async()=>{const next=new Map(structuredClone([...rows]));const value=await fn({get:async p=>next.get(p),create:(p,v)=>{if(next.has(p))throw Error('exists');next.set(p,structuredClone(v));}});rows.clear();for(const x of next)rows.set(...x);return value;});chain=task.catch(()=>{});return task;}};
 const request={assertion:'fake-secret',operationId:'op',operatorUid:'operator',...scope,planId:'fixture',action:'issue',validFrom:1,expiresAt:500,approvalExpiresAt:400};
 const options={enabled:true,projectId:'cave-pos',store,catalog:new Map([['fixture',{enabled:true,features:[]}]]),verifyApprover:async()=>({projectId:'cave-pos',uid:'admin',expiresAt:600}),validateWindow:(c,time)=>c.expiresAt-time<=1000,now:()=>100};
 return {rows,store,request,options};
}
test('creator defaultoff, missing policy and unapproved principals deny',async()=>{
 const f=fixture();for(const patch of [{enabled:false},{validateWindow:undefined},{verifyApprover:async()=>null},{projectId:'other'}])await assert.rejects(createPosApprovalCreator({...f.options,...patch})(f.request));assert.equal(f.rows.size,7);
});
test('concurrent exact request creates immutable approval and audit without secrets',async()=>{
 const f=fixture(),create=createPosApprovalCreator(f.options);const [a,b]=await Promise.all([create(f.request),create(f.request)]);assert.equal(a.replayed,false);assert.equal(b.replayed,true);assert.equal(f.rows.size,9);assert.equal(f.rows.get('posSaasApprovalAudit/op').actorUid,'admin');assert.equal(JSON.stringify([...f.rows]).includes('fake-secret'),false);assert.deepEqual(f.rows.get('orders/keep'),{total:5});
 await assert.rejects(create({...f.request,expiresAt:501}));
});
test('revoked authority, wrong target links and invalid policy deny',async()=>{
 for(const mutate of [f=>f.rows.get('posSaasApprovers/admin').state='revoked',f=>f.rows.get('posSaasApprovers/admin').actions=['issue'],f=>f.rows.get('posRegisters/reg').organizationId='foreign',f=>f.rows.get('posSaasOperators/operator').actions=[],f=>f.options.validateWindow=()=>false]){
 const f=fixture();mutate(f);await assert.rejects(createPosApprovalCreator(f.options)(f.request));assert.equal(f.rows.size,7);
 }
});
test('revoked replay stays revoked and audit write failure rolls back approval',async()=>{
 const f=fixture(),create=createPosApprovalCreator(f.options);await create(f.request);f.rows.get('posSaasApprovals/op').state='revoked';await assert.rejects(create(f.request));
 const g=fixture(),base=g.store.atomic;g.options.store={projectId:'cave-pos',atomic:fn=>base(tx=>fn({...tx,create:(p,v)=>{if(p.startsWith('posSaasApprovalAudit/'))throw Error('fixture failure');tx.create(p,v);}}))};await assert.rejects(createPosApprovalCreator(g.options)(g.request));assert.equal(g.rows.size,7);
});
test('audit replay rejects corruption of fields, action or timestamp',async()=>{
 for(const mutate of [a=>a.organizationId='foreign',a=>a.expiresAt=999,a=>a.auditAction='other',a=>a.createdAt=-1]){
 const f=fixture(),create=createPosApprovalCreator(f.options);await create(f.request);mutate(f.rows.get('posSaasApprovalAudit/op'));await assert.rejects(create(f.request));
 }
});
