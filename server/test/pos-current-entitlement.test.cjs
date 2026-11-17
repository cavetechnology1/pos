'use strict';
const {test}=require('node:test');const assert=require('node:assert/strict');
const {generateKeyPairSync,sign}=require('node:crypto');
const {createPosCurrentEntitlementPredicate}=require('../pos-current-entitlement.cjs');
const {createPosEntitlementVerifier}=require('../pos-entitlement-signature.cjs');
const {resolvePosPlan}=require('../pos-plan-entitlements.cjs');
const claim={entitlementId:'license',revision:1,projectId:'cave-pos',kind:'pos-plan',planId:'fixture',organizationId:'org',branchId:'branch',registerId:'register',validFrom:50,expiresAt:200};
function fixture(){
 const rows=new Map([['posEntitlements/license',{...claim,state:'active',revokedAt:null}],['orders/untouched',{total:50}]]);
 let reads=0,time=100;
 const store={projectId:'cave-pos',readSnapshot:async fn=>fn({get:async path=>{reads++;return structuredClone(rows.get(path));}})};
 const options={enabled:true,projectId:'cave-pos',store,now:()=>time};
 return {rows,store,options,predicate:createPosCurrentEntitlementPredicate(options),reads:()=>reads,setTime:v=>{time=v;}};
}
test('exact active lifecycle is current and only reads entitlement path',async()=>{
 const f=fixture(),before=structuredClone(f.rows);assert.equal(await f.predicate(claim),true);assert.equal(f.reads(),1);assert.deepEqual(f.rows,before);
});
test('disabled wrong-project and malformed claims fail without reading',async()=>{
 const f=fixture();
 for(const options of [{...f.options,enabled:false},{...f.options,projectId:'shops'},{...f.options,store:{...f.store,projectId:'shops'}}])
 assert.equal(await createPosCurrentEntitlementPredicate(options)(claim),false);
 for(const patch of [{revision:0},{revision:1.5},{revision:NaN},{entitlementId:'../escape'},{projectId:'shops'},{kind:'restaurant-plan'},{validFrom:-1},{expiresAt:50},{addons:[]},{planId:'free_offline'}])
 assert.equal(await f.predicate({...claim,...patch}),false);
 assert.equal(f.reads(),0);
});
test('each immutable lifecycle field mismatch and revoked/missing records deny',async()=>{
 for(const key of Object.keys(claim)) {const f=fixture();f.rows.get('posEntitlements/license')[key]=typeof claim[key]==='number'?claim[key]+1:'different';assert.equal(await f.predicate(claim),false,key);}
 for(const patch of [{state:'superseded'},{revokedAt:100},{revokedAt:undefined},{addons:[]}]) {const f=fixture();Object.assign(f.rows.get('posEntitlements/license'),patch);assert.equal(await f.predicate(claim),false);}
 const f=fixture();f.rows.delete('posEntitlements/license');assert.equal(await f.predicate(claim),false);
});
test('window checked after store read with safe finite clock and failures deny',async()=>{
 const f=fixture();for(const time of [49,200,NaN,Infinity,-1]){f.setTime(time);assert.equal(await f.predicate(claim),false);}
 f.setTime(50);assert.equal(await f.predicate(claim),true);
 const slow={projectId:'cave-pos',readSnapshot:async fn=>fn({get:async()=>{f.setTime(200);return f.rows.get('posEntitlements/license');}})};
 assert.equal(await createPosCurrentEntitlementPredicate({...f.options,store:slow})(claim),false);
 assert.equal(await createPosCurrentEntitlementPredicate({...f.options,store:{projectId:'cave-pos',readSnapshot:async()=>{throw Error('unavailable');}}})(claim),false);
});
test('RSA verified plans become free after revocation supersession expiry or store failure',async()=>{
 const f=fixture(),pair=generateKeyPairSync('rsa',{modulusLength:2048});
 const token=value=>{const body=Buffer.from(JSON.stringify(value)).toString('base64url');return body+'.'+sign('RSA-SHA256',Buffer.from(body),pair.privateKey).toString('base64url');};
 const verifier=createPosEntitlementVerifier({publicKey:pair.publicKey.export({type:'spki',format:'pem'}),verifyCurrentEntitlement:f.predicate});
 const resolve=signed=>resolvePosPlan({enabled:true,signedEntitlement:signed,scope:claim,catalog:new Map([['fixture',{enabled:true,features:['FIXTURE']}]]),verifySignedEntitlement:verifier,now:100,clock:()=>100});
 const first=token(claim);assert.equal((await resolve(first)).onlinePlan,true);
 f.rows.get('posEntitlements/license').revokedAt=100;assert.equal((await resolve(first)).planId,'free_offline');
 f.rows.set('posEntitlements/license',{...claim,revision:2,state:'active',revokedAt:null});assert.equal((await resolve(first)).planId,'free_offline');
 const second=token({...claim,revision:2});assert.equal((await resolve(second)).onlinePlan,true);
 f.setTime(200);assert.equal((await resolve(second)).planId,'free_offline');
 f.setTime(100);f.store.readSnapshot=async()=>{throw Error('unavailable');};assert.equal((await resolve(second)).planId,'free_offline');
 assert.deepEqual(f.rows.get('orders/untouched'),{total:50});
});
