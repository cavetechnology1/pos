'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const {resolvePosPlan}=require('../pos-plan-entitlements.cjs');
const scope={organizationId:'o',branchId:'b',registerId:'r'};
const claim=()=>({projectId:'cave-pos',kind:'pos-plan',...scope,planId:'fixture-only',validFrom:10,expiresAt:200});
const options=(claims=claim())=>({enabled:true,signedEntitlement:'fake-signed',scope,
  now:100,clock:()=>100,catalog:new Map([['fixture-only',{enabled:true,features:['FIXTURE_CAPABILITY']}]]),
  verifySignedEntitlement:async()=>claims});
test('default/free baseline requires no account or signature service',async()=>{
  let called=false;const result=await resolvePosPlan({...options(),enabled:false,
    verifySignedEntitlement:async()=>{called=true;}});
  assert.equal(result.planId,'free_offline');assert.equal(result.onlinePlan,false);assert.equal(called,false);
});
test('valid fake verified plan uses trusted catalog not supplied features',async()=>{
  const result=await resolvePosPlan(options({...claim(),features:['INJECTED_ADMIN']}));
  assert.deepEqual(result.features,['FIXTURE_CAPABILITY']);assert.equal(result.onlinePlan,true);
});
test('expiry, foreign scope/project, future activation and addons remain free',async()=>{
  for(const patch of [{expiresAt:100},{validFrom:101},{organizationId:'foreign'},
    {branchId:'foreign'},{registerId:'foreign'},{projectId:'cave-shops'},{addons:[]},{addOns:[]},
    {planId:'unknown'}]) assert.equal((await resolvePosPlan(options({...claim(),...patch}))).planId,'free_offline');
});
test('invalid signature or unavailable verification never blocks free baseline',async()=>{
  assert.equal((await resolvePosPlan({...options(),verifySignedEntitlement:async()=>{throw Error('invalid');}})).planId,'free_offline');
  assert.equal((await resolvePosPlan({...options(),catalog:new Map()})).planId,'free_offline');
});

test('invalid clock fails closed before entitlement verification',async()=>{
  for(const now of [NaN,Infinity,-Infinity,-1]) {
    let called=false;
    const result=await resolvePosPlan({...options(),now,
      verifySignedEntitlement:async()=>{called=true;return claim();}});
    assert.equal(result.planId,'free_offline');assert.equal(called,false);
  }
});
