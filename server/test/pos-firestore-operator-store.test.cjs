'use strict';
const {test}=require('node:test');const assert=require('node:assert/strict');
const {createPosFirestoreOperatorStore}=require('../pos-firestore-operator-store.cjs');
test('operator store is disabled/pinned/read-only and forbids unrelated paths',async()=>{
 let reads=0;const firestore={projectId:'cave-pos',doc:p=>p,runTransaction:async(fn,opts)=>{assert.deepEqual(opts,{readOnly:true});return fn({get:async()=>{reads++;return {exists:true,data:()=>({fixture:true})};}});}};
 for(const config of [{firestore},{enabled:true,firestore:{...firestore,projectId:'other'}}])await assert.rejects(createPosFirestoreOperatorStore(config).readSnapshot(()=>{}));assert.equal(reads,0);
 const store=createPosFirestoreOperatorStore({enabled:true,firestore});let escaped;
 await store.readSnapshot(async tx=>{escaped=tx;assert.deepEqual(Object.keys(tx),['get']);await tx.get('posSaasOperators/operator');await tx.get('posSaasApprovals/op');});
 for(const path of ['orders/o','accountAdmission/u','posEntitlements/e','posSaasOperators/u/child/x'])await assert.rejects(store.readSnapshot(tx=>tx.get(path)));
 await assert.rejects(escaped.get('posSaasOperators/operator'));assert.equal(reads,2);
});
