'use strict';
// Explicit opt-in local emulator only. Never discovers credentials or live hosts.
const assert=require('node:assert/strict');
const {randomUUID}=require('node:crypto');
const host=process.env.FIRESTORE_EMULATOR_HOST;
if(host!=='127.0.0.1:18089' || !process.env.POS_FIREBASE_ADMIN_PATH)
 throw Error('Set explicit local emulator host and installed Admin SDK path');
const {createRequire}=require('node:module');
const installedRequire=createRequire(require.resolve(process.env.POS_FIREBASE_ADMIN_PATH));
const {Firestore}=installedRequire('@google-cloud/firestore');
const {createPosFirestoreStore}=require('../server/pos-firestore-store.cjs');
const {createPosRetirementHandler}=require('../server/pos-access-retirement.cjs');
const db=new Firestore({projectId:'cave-pos',host,ssl:false});
(async()=>{
 const uid='fixture_'+randomUUID().replaceAll('-',''),store=createPosFirestoreStore({enabled:true,firestore:db});
 const admission=`accountAdmission/${uid}`,business=`orders/${uid}`;
 await db.doc(admission).set({centralUid:uid,epoch:1,state:'central-managed',counter:0});
 await db.doc('caveAuthPolicy/rollout').set({mode:'required'});
 await db.doc(business).set({total:5,fixture:true});
 await Promise.all([1,2].map(()=>store.atomic(async tx=>{
   const row=await tx.get(admission);tx.set(admission,{...row,counter:row.counter+1});
 })));
 assert.equal((await db.doc(admission).get()).data().counter,2);
 await assert.rejects(store.atomic(async tx=>{
   tx.set(`caveSessions/${uid}`,{fixture:true});tx.set(business,{total:99});
 }));
 assert.equal((await db.doc(`caveSessions/${uid}`).get()).exists,false);
 const handler=createPosRetirementHandler({enabled:true,projectId:'cave-pos',store,
   centralServiceIdentity:'fixture',serviceAudience:'fixture',rateLimit:async()=>{},
   verifyCentralCaller:async()=>({identity:'fixture',audience:'fixture'})});
 const request={method:'POST',action:'retire-access',headers:{'content-type':'application/json',authorization:'Bearer fixture'},
 body:{centralUid:uid,productUid:uid,operationId:'x'.repeat(43),priorEpoch:1,targetEpoch:2}};
 const first=await handler(request);assert.equal(first.status,200);
 assert.deepEqual(await handler(request),first);
 assert.equal((await db.doc(admission).get()).data().state,'revoking');
 assert.deepEqual((await db.doc(business).get()).data(),{total:5,fixture:true});
 console.log('PASS: real emulator concurrent transactions, rollback, retirement retry, business preservation');
})().finally(async()=>{await db.terminate();}).catch(error=>{console.error(error);process.exitCode=1;});
