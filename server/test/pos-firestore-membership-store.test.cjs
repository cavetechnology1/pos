'use strict';
const {test}=require('node:test');const assert=require('node:assert/strict');
const {createPosFirestoreMembershipStore}=require('../pos-firestore-membership-store.cjs');
function fixture(projectId='cave-pos'){
 let calls=0;const reads=[];
 const firestore={projectId,doc:p=>p,runTransaction:async(fn,opts)=>{
  calls++;assert.deepEqual(opts,{readOnly:true});
  return fn({get:async path=>{reads.push(path);return {exists:path!=='posRegisters/missing',data:()=>({fixture:true})};}});
 }};
 return {firestore,reads,calls:()=>calls};
}
test('membership store denies disabled, absent and foreign SDK without reads',async()=>{
 for(const options of [{},{enabled:true,firestore:fixture('cave-shops').firestore}])
  await assert.rejects(createPosFirestoreMembershipStore(options).readSnapshot(async()=>{}));
 const f=fixture();await assert.rejects(createPosFirestoreMembershipStore({firestore:f.firestore}).readSnapshot(async()=>{}));assert.equal(f.calls(),0);
});
test('membership store reads only coherent membership namespace and exposes no writes',async()=>{
 const f=fixture();const s=createPosFirestoreMembershipStore({enabled:true,firestore:f.firestore});
 await s.readSnapshot(async tx=>{
  assert.deepEqual(Object.keys(tx),['get']);
  for(const path of ['posInstallations/i','posOrganizations/o','posBranches/b','posRegisters/r','posMemberships/o/users/u'])assert.deepEqual(await tx.get(path),{fixture:true});
  assert.equal(await tx.get('posRegisters/missing'),undefined);
 });assert.equal(f.calls(),1);
});
test('membership store rejects other data paths and escaped handles',async()=>{
 const f=fixture();const s=createPosFirestoreMembershipStore({enabled:true,firestore:f.firestore});
 for(const path of ['orders/o','profiles/u','accountAdmission/u','posMemberships/u','posMemberships/o/users/u/child/x','posRegisters/../r','posRegisters/','posMemberships/o/admin/u'])
  await assert.rejects(s.readSnapshot(tx=>tx.get(path)));
 assert.equal(f.reads.length,0);let escaped;
 await s.readSnapshot(tx=>{escaped=tx;});await assert.rejects(escaped.get('posRegisters/r'));
});
