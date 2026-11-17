'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createPosInstallationAuthorizer } = require('../pos-installation-authorizer.cjs');
const { createPosOnlinePlanGate } = require('../pos-online-plan-gate.cjs');
function fixture() {
  const base = {projectId:'cave-pos',state:'active',revokedAt:null};
  const rows = new Map([
    ['posInstallations/device', {...base,installationId:'device',organizationId:'org',branchId:'branch',registerId:'register'}],
    ['posOrganizations/org', {...base,organizationId:'org'}],
    ['posBranches/branch', {...base,branchId:'branch',organizationId:'org'}],
    ['posRegisters/register', {...base,registerId:'register',organizationId:'org',branchId:'branch',installationId:'device'}],
    ['posMemberships/org/users/user', {...base,productUid:'user',organizationId:'org',allowedRegisterIds:['register']}],
    ['orders/untouched', {amount:20}], ['localStaff/untouched', {role:'owner'}],
  ]);
  let reads=0;
  const store={projectId:'cave-pos',readSnapshot:async fn=>{
    const snapshot=structuredClone(rows);
    return fn({get:async path=>{reads++;return snapshot.get(path);}});
  }};
  const authorize=createPosInstallationAuthorizer({enabled:true,projectId:'cave-pos',store});
  return {rows,store,authorize,reads:()=>reads};
}
const input={productUid:'user',installationId:'device'};
test('exact active server hierarchy authorizes minimal frozen scope without writes',async()=>{
  const f=fixture(), before=structuredClone(f.rows);
  const result=await f.authorize({...input,role:'owner',organizationId:'evil',registerId:'evil'});
  assert.deepEqual(result,{organizationId:'org',branchId:'branch',registerId:'register'});
  assert.equal(Object.isFrozen(result),true); assert.deepEqual(f.rows,before);assert.equal(f.reads(),5);
});
test('default disabled wrong project and invalid selectors make no store calls',async()=>{
  const f=fixture();
  for(const patch of [{},{enabled:true,projectId:'shops'},{enabled:true,projectId:'cave-pos',store:{...f.store,projectId:'shops'}}])
    assert.equal(await createPosInstallationAuthorizer({store:f.store,...patch})(input),null);
  for(const productUid of ['../x','','x'.repeat(129),null]) assert.equal(await f.authorize({...input,productUid}),null);
  for(const installationId of ['../x','','x'.repeat(129),null]) assert.equal(await f.authorize({...input,installationId}),null);
  assert.equal(f.reads(),0);
});
test('missing revoked inactive and wrong-project records all fail closed',async()=>{
  for(const key of [...fixture().rows.keys()].filter(k=>k.startsWith('pos'))) {
    for(const patch of [null,{state:'inactive'},{revokedAt:1},{revokedAt:undefined},{projectId:'cave-shops'}]) {
      const f=fixture(); if(patch===null) f.rows.delete(key); else Object.assign(f.rows.get(key),patch);
      assert.equal(await f.authorize(input),null,`${key} ${JSON.stringify(patch)}`);
    }
  }
});
test('every hierarchy binding and explicit register membership is required',async()=>{
  const cases={
    'posInstallations/device':['installationId','organizationId','branchId','registerId'],
    'posOrganizations/org':['organizationId'],
    'posBranches/branch':['branchId','organizationId'],
    'posRegisters/register':['registerId','organizationId','branchId','installationId'],
    'posMemberships/org/users/user':['productUid','organizationId'],
  };
  for(const [key,fields] of Object.entries(cases)) for(const field of fields) {
    const f=fixture();f.rows.get(key)[field]='foreign';assert.equal(await f.authorize(input),null,`${key}/${field}`);
  }
  for(const allowedRegisterIds of [undefined,[],['other'],['*'],['register','../evil']]) {
    const f=fixture();Object.assign(f.rows.get('posMemberships/org/users/user'),{allowedRegisterIds,role:'owner'});
    assert.equal(await f.authorize(input),null);
  }
  assert.equal(await fixture().authorize({...input,productUid:'other'}),null);
});
test('store failures deny and membership removal is rechecked on each plan request',async()=>{
  const f=fixture();
  assert.equal(await createPosInstallationAuthorizer({enabled:true,projectId:'cave-pos',store:{projectId:'cave-pos',readSnapshot:async()=>{throw Error('unavailable');}}})(input),null);
  const claim={projectId:'cave-pos',kind:'pos-plan',organizationId:'org',branchId:'branch',registerId:'register',planId:'synthetic',validFrom:1,expiresAt:200};
  const gate=createPosOnlinePlanGate({enabled:true,bridge:{projectId:'cave-pos',sessionLease:async()=>({projectId:'cave-pos',productUid:'user',expiresAt:1000})},authorizeInstallation:f.authorize,
    catalog:new Map([['synthetic',{enabled:true,features:['SYNTHETIC']}]]),verifySignedEntitlement:async()=>claim,now:()=>100});
  const request={bearer:'fake',installationId:'device',signedEntitlement:'fake'};
  assert.equal((await gate(request)).onlinePlan,true);
  f.rows.get('posMemberships/org/users/user').revokedAt=100;
  assert.equal((await gate(request)).planId,'free_offline');
  assert.deepEqual(f.rows.get('orders/untouched'),{amount:20});
});
