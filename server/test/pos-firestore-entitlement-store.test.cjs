'use strict';
const {test}=require('node:test');const assert=require('node:assert/strict');
const {createPosFirestoreEntitlementStore}=require('../pos-firestore-entitlement-store.cjs');
test('entitlement store default off, pinned project and readonly namespace',async()=>{
 let reads=0;const firestore={projectId:'cave-pos',doc:p=>p,runTransaction:async(fn,opts)=>{assert.deepEqual(opts,{readOnly:true});return fn({get:async()=>{reads++;return {exists:true,data:()=>({revision:1})};}});}};
 await assert.rejects(createPosFirestoreEntitlementStore({firestore}).readSnapshot(()=>{}));
 await assert.rejects(createPosFirestoreEntitlementStore({enabled:true,firestore:{...firestore,projectId:'cave-restaurants'}}).readSnapshot(()=>{}));assert.equal(reads,0);
 const store=createPosFirestoreEntitlementStore({enabled:true,firestore});let escaped;
 assert.deepEqual(await store.readSnapshot(tx=>{escaped=tx;assert.deepEqual(Object.keys(tx),['get']);return tx.get('posEntitlements/e');}),{revision:1});
 for(const path of ['orders/o','posMemberships/o/users/u','posEntitlements/e/child/x','posEntitlements/'])await assert.rejects(store.readSnapshot(tx=>tx.get(path)));
 await assert.rejects(escaped.get('posEntitlements/e'));assert.equal(reads,1);
});
