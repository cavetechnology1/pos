'use strict';
const {test}=require('node:test');const assert=require('node:assert/strict');
const {generateKeyPairSync,sign}=require('node:crypto');
const {createPosRetirementHandler}=require('../pos-access-retirement.cjs');
const {createPosAccountsBridge}=require('../pos-accounts-bridge.cjs');
const {createPosEntitlementVerifier}=require('../pos-entitlement-signature.cjs');
const {resolvePosPlan}=require('../pos-plan-entitlements.cjs');
const {CLIENT_ID}=require('../pos-native-handler.cjs');
function retirementFixture(){
 const sessionId='s'.repeat(43),now=Date.now();
 const rows=new Map([['caveAuthPolicy/rollout',{mode:'required'}],
 ['accountAdmission/u',{centralUid:'central',epoch:1,state:'central-managed'}],
 [`caveSessions/${sessionId}`,{productUid:'u',centralUid:'central',epoch:1,brokerClientId:CLIENT_ID,revokedAt:null,expiresAt:now+60000}],
 ['orders/real',{total:5}],['stock/real',{qty:4}],['profiles/real',{name:'kept'}]]);
 let tail=Promise.resolve();const store={atomic:fn=>{const op=tail.then(async()=>{const next=new Map(rows);
 const result=await fn({get:async k=>next.get(k),set:(k,v)=>next.set(k,v)});rows.clear();for(const[k,v]of next)rows.set(k,v);return result;});tail=op.catch(()=>{});return op;}};
 const request={method:'POST',action:'retire-access',headers:{'content-type':'application/json',authorization:'Bearer fake-workload'},
 body:{centralUid:'central',productUid:'u',operationId:'o'.repeat(43),priorEpoch:1,targetEpoch:2}};
 const opts={enabled:true,projectId:'cave-pos',store,centralServiceIdentity:'accounts@fixture',serviceAudience:'https://pos.example.test',
 verifyCentralCaller:async()=>({identity:'accounts@fixture',audience:'https://pos.example.test'}),rateLimit:async()=>{}};
 const bridge=createPosAccountsBridge({enabled:true,projectId:'cave-pos',store,backchannel:{},auth:{verifyIdToken:async()=>({uid:'u',aud:'cave-pos',iss:'https://securetoken.google.com/cave-pos',firebase:{sign_in_provider:'custom'},cave_sid:sessionId,cave_epoch:1,exp:Math.floor(now/1000)+3600})}});
 return {rows,request,opts,bridge};
}
test('authenticated retirement closes existing lease, exact retry preserves all business data',async()=>{
 const f=retirementFixture(),before=new Map(f.rows),handler=createPosRetirementHandler(f.opts);
 assert.equal((await f.bridge.sessionLease('fake')).productUid,'u');
 const first=await handler(f.request);assert.equal(first.status,200);
 assert.deepEqual(await handler(f.request),first);await assert.rejects(f.bridge.sessionLease('fake'));
 for(const key of ['orders/real','stock/real','profiles/real'])assert.deepEqual(f.rows.get(key),before.get(key));
});
test('disabled, wrong caller/audience, mismatched operation and foreign identity cannot mutate',async()=>{
 for(const patch of [{enabled:false},{projectId:'cave-shops'},
 {verifyCentralCaller:async()=>({identity:'evil',audience:'https://pos.example.test'})},
 {verifyCentralCaller:async()=>({identity:'accounts@fixture',audience:'wrong'})}]){
 const f=retirementFixture(),before=[...f.rows];assert.equal((await createPosRetirementHandler({...f.opts,...patch})(f.request)).status,503);assert.deepEqual([...f.rows],before);}
 const f=retirementFixture(),handler=createPosRetirementHandler(f.opts);await handler(f.request);const before=[...f.rows];
 assert.equal((await handler({...f.request,body:{...f.request.body,operationId:'x'.repeat(43)}})).status,503);assert.deepEqual([...f.rows],before);
});
const pair=generateKeyPairSync('rsa',{modulusLength:2048});
const pem=pair.publicKey.export({type:'spki',format:'pem'});
const claim={projectId:'cave-pos',kind:'pos-plan',organizationId:'o',branchId:'b',registerId:'r',planId:'fixture',validFrom:1,expiresAt:200};
function signed(value,key=pair.privateKey){const body=Buffer.from(JSON.stringify(value)).toString('base64url');return body+'.'+sign('RSA-SHA256',Buffer.from(body),key).toString('base64url');}
test('real synthetic signature qualifies only current scoped catalog plan',async()=>{
 const verifier=createPosEntitlementVerifier({publicKey:pem,verifyCurrentEntitlement:async()=>true});
 const options={enabled:true,signedEntitlement:signed(claim),scope:claim,catalog:new Map([['fixture',{enabled:true,features:['FIXTURE']}]]),verifySignedEntitlement:verifier,now:100};
 assert.equal((await resolvePosPlan(options)).onlinePlan,true);
 for(const token of [signed({...claim,registerId:'other'}),signed(claim).replace(/.$/,'!'),signed({...claim,expiresAt:100})])
 assert.equal((await resolvePosPlan({...options,signedEntitlement:token})).planId,'free_offline');
 const revoked=createPosEntitlementVerifier({publicKey:pem,verifyCurrentEntitlement:async()=>false});
 assert.equal((await resolvePosPlan({...options,verifySignedEntitlement:revoked})).planId,'free_offline');
});
test('wrong pinned key or missing current-state verifier rejects signed token',async()=>{
 const other=generateKeyPairSync('rsa',{modulusLength:2048}).publicKey.export({type:'spki',format:'pem'});
 for(const options of [{publicKey:other,verifyCurrentEntitlement:async()=>true},{publicKey:pem}])
 await assert.rejects(createPosEntitlementVerifier(options)(signed(claim)));
});
