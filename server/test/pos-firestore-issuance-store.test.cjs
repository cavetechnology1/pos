'use strict';
const {test}=require('node:test');const assert=require('node:assert/strict');
const {createPosFirestoreIssuanceStore}=require('../pos-firestore-issuance-store.cjs');
function fixture(){const rows=new Map();let calls=0;const firestore={projectId:'cave-pos',doc:p=>p,runTransaction:async fn=>{calls++;const next=new Map(structuredClone([...rows]));const result=await fn({get:async p=>({exists:next.has(p),data:()=>next.get(p)}),set:(p,v)=>next.set(p,v)});rows.clear();for(const x of next)rows.set(...x);return result;}};return {rows,firestore,calls:()=>calls};}
test('issuance store defaultoff/pinned project denies before SDK call',async()=>{
 const f=fixture();for(const config of [{firestore:f.firestore},{enabled:true,firestore:{...f.firestore,projectId:'other'}}])await assert.rejects(createPosFirestoreIssuanceStore(config).atomic(()=>{}));assert.equal(f.calls(),0);
});
test('only issuance records roundtrip and forbidden paths rollback',async()=>{
 const f=fixture(),store=createPosFirestoreIssuanceStore({enabled:true,firestore:f.firestore}),path='posEntitlements/'+'a'.repeat(64);
 await store.atomic(async tx=>{assert.equal(await tx.get(path),undefined);tx.set(path,{revision:1});tx.set('posEntitlementOperations/op',{revision:1});});assert.equal(f.rows.size,2);
 for(const bad of ['orders/o','accountAdmission/u','posMemberships/o/users/u','posEntitlements/not-hash','posEntitlementOperations/../x'])await assert.rejects(store.atomic(async tx=>{tx.set(path,{revision:2});tx.set(bad,{bad:true});}));assert.equal(f.rows.get(path).revision,1);
});
test('read-after-write and escaped handles deny',async()=>{
 const f=fixture(),store=createPosFirestoreIssuanceStore({enabled:true,firestore:f.firestore});let escaped;
 await store.atomic(tx=>{escaped=tx;});await assert.rejects(escaped.get('posEntitlementOperations/op'));assert.throws(()=>escaped.set('posEntitlementOperations/op',{}));
 await assert.rejects(store.atomic(async tx=>{tx.set('posEntitlementOperations/op',{});await tx.get('posEntitlementOperations/op');}));assert.equal(f.rows.size,0);
});
test('transaction permits approval reads but cannot mutate operator authority',async()=>{
 const f=fixture(),store=createPosFirestoreIssuanceStore({enabled:true,firestore:f.firestore});
 await store.atomic(async tx=>{await tx.get('posSaasOperators/u');await tx.get('posSaasApprovals/op');});
 for(const path of ['posSaasOperators/u','posSaasApprovals/op'])await assert.rejects(store.atomic(tx=>tx.set(path,{state:'active'})));assert.equal(f.rows.size,0);
});
