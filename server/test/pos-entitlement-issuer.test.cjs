'use strict';
const {test}=require('node:test');const assert=require('node:assert/strict');
const {generateKeyPairSync,sign}=require('node:crypto');
const {createPosEntitlementIssuer}=require('../pos-entitlement-issuer.cjs');
const {createPosCurrentEntitlementPredicate}=require('../pos-current-entitlement.cjs');
const {createPosEntitlementVerifier}=require('../pos-entitlement-signature.cjs');
const {createPosPlanCatalog}=require('../pos-plan-catalog.cjs');
function fixture(){
 const rows=new Map([['orders/keep',{total:5}]]);let chain=Promise.resolve(),signs=0;
 const store={projectId:'cave-pos',readSnapshot:fn=>fn({get:async p=>rows.get(p)}),atomic:fn=>{
  const run=chain.then(async()=>{const next=new Map(structuredClone([...rows]));const result=await fn({get:async p=>next.get(p),set:(p,v)=>next.set(p,structuredClone(v))});rows.clear();for(const x of next)rows.set(...x);return result;});chain=run.catch(()=>{});return run;
 }};
 const keys=generateKeyPairSync('rsa',{modulusLength:2048});
 const signClaim=async claim=>{signs++;const body=Buffer.from(JSON.stringify(claim)).toString('base64url');return body+'.'+sign('RSA-SHA256',Buffer.from(body),keys.privateKey).toString('base64url');};
 const approval={projectId:'cave-pos',operationId:'op1',organizationId:'org',branchId:'branch',registerId:'reg',planId:'fixture',validFrom:1,expiresAt:5000};
 const options={enabled:true,projectId:'cave-pos',store,catalog:createPosPlanCatalog({enabled:true,projectId:'cave-pos',plans:[{planId:'fixture',enabled:true,features:['FIXTURE_ONLY']}]}),approveCommand:async()=>approval,revalidateApproval:async()=>approval,signClaim,now:()=>100};
 return {rows,store,approval,options,signs:()=>signs,verify:createPosEntitlementVerifier({publicKey:keys.publicKey.export({type:'spki',format:'pem'}),verifyCurrentEntitlement:createPosCurrentEntitlementPredicate({enabled:true,projectId:'cave-pos',store,now:()=>100})})};
}
test('issuer disabled/unapproved/foreign commands cannot write or sign',async()=>{
 const f=fixture();await assert.rejects(createPosEntitlementIssuer({...f.options,enabled:false})({}));
 await assert.rejects(createPosEntitlementIssuer({...f.options,approveCommand:async()=>null})({}));
 await assert.rejects(createPosEntitlementIssuer({...f.options,projectId:'cave-restaurants'})({}));assert.equal(f.signs(),0);assert.equal(f.rows.size,1);
});
test('duplicate concurrent issue atomically stores one exact signed result',async()=>{
 const f=fixture(),issue=createPosEntitlementIssuer(f.options);const [a,b]=await Promise.all([issue({}),issue({})]);
 assert.equal(a.token,b.token);assert.equal(a.entitlementId,b.entitlementId);assert.equal(f.signs(),1);assert.equal(a.revision,1);assert.equal(b.replayed,true);assert.equal((await f.verify(a.token)).planId,'fixture');assert.deepEqual(f.rows.get('orders/keep'),{total:5});
});
test('renewal explicitly supersedes same stable scope and old retries cannot resurrect',async()=>{
 const f=fixture(),issue=createPosEntitlementIssuer(f.options),first=await issue({});
 f.approval={...f.approval}; // original approval is still held by callback
 const renewed={...f.approval,operationId:'op2',expiresAt:8000};
 const second=await createPosEntitlementIssuer({...f.options,approveCommand:async()=>renewed,revalidateApproval:async()=>renewed})({});
 assert.equal(second.entitlementId,first.entitlementId);assert.equal(second.revision,2);await assert.rejects(f.verify(first.token));assert.equal((await f.verify(second.token)).expiresAt,8000);await assert.rejects(issue({}));
});
test('operation reuse with changed approved window is denied',async()=>{
 const f=fixture(),issue=createPosEntitlementIssuer(f.options);await issue({});f.approval.expiresAt=9000;await assert.rejects(issue({}));assert.equal(f.signs(),1);
});
test('sign failure rolls back; disabled catalog and expired approval deny',async()=>{
 const f=fixture();await assert.rejects(createPosEntitlementIssuer({...f.options,signClaim:async()=>{throw Error('fixture');}})({}));assert.equal(f.rows.size,1);
 f.options.catalog.set('fixture',{enabled:false,features:[]});await assert.rejects(createPosEntitlementIssuer(f.options)({}));
 f.options.catalog.set('fixture',{enabled:true,features:[]});f.approval.expiresAt=50;await assert.rejects(createPosEntitlementIssuer(f.options)({}));assert.equal(f.rows.size,1);
});
test('revoked latest entitlement cannot be returned by replay',async()=>{
 const f=fixture(),issue=createPosEntitlementIssuer(f.options),a=await issue({});const p=`posEntitlements/${a.entitlementId}`;f.rows.set(p,{...f.rows.get(p),state:'revoked',revokedAt:101});await assert.rejects(issue({}));
});
test('expired replay and corrupted current/operation records deny',async()=>{
 for(const mutate of [
  (f,a)=>f.options.now=()=>6000,
  (f,a)=>f.rows.get(`posEntitlements/${a.entitlementId}`).projectId='other',
  (f,a)=>f.rows.get(`posEntitlements/${a.entitlementId}`).organizationId='other',
  (f,a)=>f.rows.get(`posEntitlements/${a.entitlementId}`).expiresAt=6000,
  f=>f.rows.get('posEntitlementOperations/op1').projectId='other',
  f=>f.rows.get('posEntitlementOperations/op1').revision='1']){
  const f=fixture(),a=await createPosEntitlementIssuer(f.options)({});mutate(f,a);
  await assert.rejects(createPosEntitlementIssuer(f.options)({}));assert.equal(f.signs(),1);
 }
});
test('two distinct concurrent operations serialize into unique revisions',async()=>{
 const f=fixture();const issue=createPosEntitlementIssuer({...f.options,approveCommand:async command=>({...f.approval,operationId:command.operationId}),revalidateApproval:async command=>({...f.approval,operationId:command.operationId})});
 const [a,b]=await Promise.all([issue({operationId:'a'}),issue({operationId:'b'})]);
 assert.equal(a.entitlementId,b.entitlementId);assert.deepEqual([a.revision,b.revision],[1,2]);await assert.rejects(f.verify(a.token));assert.equal((await f.verify(b.token)).revision,2);
});
test('transaction failure after entitlement write rolls back operation and entitlement',async()=>{
 const f=fixture();const base=f.store.atomic;
 const store={...f.store,atomic:fn=>base(tx=>fn({...tx,set:(path,value)=>{if(path.startsWith('posEntitlementOperations/'))throw Error('fixture commit failure');tx.set(path,value);}}))};
 await assert.rejects(createPosEntitlementIssuer({...f.options,store})({}));assert.equal(f.rows.size,1);
});
test('mandatory transactional revalidation denies revoked or changed approval before writes',async()=>{
 for(const revalidateApproval of [undefined,async()=>null,async()=>({projectId:'cave-pos',operationId:'changed'})]){
 const f=fixture();await assert.rejects(createPosEntitlementIssuer({...f.options,revalidateApproval})({}));assert.equal(f.rows.size,1);assert.equal(f.signs(),0);
 }
});
