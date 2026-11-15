'use strict';
const {test}=require('node:test');const assert=require('node:assert/strict');const {createPosFirestoreApprovalStore}=require('../pos-firestore-approval-store.cjs');
test('approval adapter creates only approval/audit, authority readonly and handles bounded',async()=>{
 let creates=0;const firestore={projectId:'cave-pos',doc:p=>p,runTransaction:fn=>fn({get:async()=>({exists:false}),create:()=>creates++})};
 await assert.rejects(createPosFirestoreApprovalStore({firestore}).atomic(()=>{}));const store=createPosFirestoreApprovalStore({enabled:true,firestore});let escaped;
 await store.atomic(async tx=>{escaped=tx;assert.equal(tx.set,undefined);await tx.get('posSaasApprovers/u');tx.create('posSaasApprovals/op',{});tx.create('posSaasApprovalAudit/op',{});});assert.equal(creates,2);
 for(const path of ['posSaasApprovers/u','posSaasOperators/u','orders/o','accountAdmission/u'])await assert.rejects(store.atomic(tx=>tx.create(path,{})));assert.equal(creates,2);assert.throws(()=>escaped.create('posSaasApprovals/op',{}));
});
