'use strict';
const {test}=require('node:test');const assert=require('node:assert/strict');
const {createPosFirestoreStore}=require('../pos-firestore-store.cjs');
function fixture(projectId='cave-pos'){
 const rows=new Map([['accountAdmission/u',{epoch:1}],['orders/keep',{total:5}]]);
 let calls=0;
 const firestore={projectId,doc:p=>p,runTransaction:async fn=>{calls++;
   const next=new Map(structuredClone([...rows]));
   const value=await fn({get:async p=>({exists:next.has(p),data:()=>next.get(p)}),set:(p,v)=>next.set(p,structuredClone(v))});
   rows.clear();for(const[k,v]of next)rows.set(k,v);return value;}};
 return {rows,firestore,calls:()=>calls};
}
test('disabled and foreign project stores never contact Firestore',async()=>{
 for(const options of [{},{enabled:true}]){
 const f=fixture(options.enabled?'cave-shops':'cave-pos');
 await assert.rejects(createPosFirestoreStore({...options,firestore:f.firestore}).atomic(async()=>{}));assert.equal(f.calls(),0);}
});
test('identity records round-trip atomically without business writes',async()=>{
 const f=fixture(),store=createPosFirestoreStore({enabled:true,firestore:f.firestore});
 assert.equal(await store.atomic(async tx=>{const row=await tx.get('accountAdmission/u');
 assert.equal(await tx.get('caveSessions/missing'),undefined);tx.set('accountAdmission/u',{epoch:row.epoch+1});return 'ok';}),'ok');
 assert.equal(f.rows.get('accountAdmission/u').epoch,2);assert.deepEqual(f.rows.get('orders/keep'),{total:5});
});
test('forbidden paths and rollout writes abort pending changes',async()=>{
 for(const path of ['orders/keep','profiles/u','accountAdmission/u/child/x','accountAdmission/../u','caveAuthPolicy/rollout']){
 const f=fixture(),before=structuredClone([...f.rows]),store=createPosFirestoreStore({enabled:true,firestore:f.firestore});
 await assert.rejects(store.atomic(async tx=>{tx.set('caveSessions/test',{ok:true});tx.set(path,{bad:true});}));
 assert.deepEqual([...f.rows],before);}
});
test('read-after-write and escaped transaction handles fail closed',async()=>{
 const f=fixture(),store=createPosFirestoreStore({enabled:true,firestore:f.firestore});let escaped;
 await store.atomic(async tx=>{escaped=tx;});await assert.rejects(escaped.get('accountAdmission/u'));
 assert.throws(()=>escaped.set('accountAdmission/u',{epoch:4}));
 await assert.rejects(store.atomic(async tx=>{tx.set('caveSessions/test',{ok:true});await tx.get('accountAdmission/u');}));
 assert.equal(f.rows.has('caveSessions/test'),false);
});
