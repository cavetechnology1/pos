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
 const bridge=createPosAccountsBridge({enabled:true,projectId:'cave-pos',store,backchannel:{post:async()=>({projectId:'cave-pos',productUid:'u',centralUid:'central',epoch:1,
 sessionId,centralSessionId:'c'.repeat(43),authTime:Math.floor(now/1000),expiresAt:now+60000,mfa:false})},auth:{
 getUser:async()=>({uid:'u',disabled:false}),createCustomToken:async()=> 'synthetic',verifyIdToken:async()=>({uid:'u',aud:'cave-pos',iss:'https://securetoken.google.com/cave-pos',firebase:{sign_in_provider:'custom'},cave_sid:sessionId,cave_epoch:1,exp:Math.floor(now/1000)+3600})}});
 return {rows,request,opts,bridge,sessionId};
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
 const options={enabled:true,signedEntitlement:signed(claim),scope:claim,catalog:new Map([['fixture',{enabled:true,features:['FIXTURE']}]]),verifySignedEntitlement:verifier,now:100,clock:()=>100};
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
const {createPosOnlinePlanGate}=require('../pos-online-plan-gate.cjs');
test('online plan follows admitted identity and installation, then retirement returns free',async()=>{
 const f=retirementFixture();let authorized=[];
 f.rows.delete(`caveSessions/${f.sessionId}`);
 await f.bridge.nativeExchange({clientId:CLIENT_ID,code:'x'.repeat(43),verifier:'v'.repeat(43),redirectUri:'http://127.0.0.1:12345/cave/callback'});
 const verifier=createPosEntitlementVerifier({publicKey:pem,verifyCurrentEntitlement:async()=>true});
 const gate=createPosOnlinePlanGate({enabled:true,bridge:f.bridge,now:()=>100,
   authorizeInstallation:async input=>{authorized.push(input);return input.productUid==='u'&&input.installationId==='registered-device'?claim:null;},
   catalog:new Map([['fixture',{enabled:true,features:['FIXTURE']}]]),verifySignedEntitlement:verifier});
 const request={bearer:'synthetic',installationId:'registered-device',signedEntitlement:signed(claim)};
 assert.equal((await gate(request)).onlinePlan,true);
 assert.deepEqual(authorized[0],{productUid:'u',installationId:'registered-device'});
 assert.equal((await gate({...request,installationId:'foreign-device'})).planId,'free_offline');
 const retire=createPosRetirementHandler(f.opts);assert.equal((await retire(f.request)).status,200);
 const calls=authorized.length;
 assert.equal((await gate(request)).planId,'free_offline');assert.equal(authorized.length,calls);
 assert.deepEqual(f.rows.get('orders/real'),{total:5});assert.deepEqual(f.rows.get('stock/real'),{qty:4});
});
test('offline/default plan gate does not contact online dependencies',async()=>{
 let called=false;const gate=createPosOnlinePlanGate({bridge:{projectId:'cave-pos',sessionLease:async()=>{called=true;}},
 authorizeInstallation:async()=>{called=true;}});
 assert.equal((await gate({bearer:'fake',installationId:'device',signedEntitlement:'fake'})).planId,'free_offline');
 assert.equal(called,false);
});
test('online plan rechecks membership and catalog on every request, failures stay free',async()=>{
 const f=retirementFixture(),before=structuredClone([...f.rows]);
 let member=true,failMembership=false,failVerifier=false;
 const catalog=new Map([['fixture',{enabled:true,features:['FIXTURE']}]]);
 const gate=createPosOnlinePlanGate({enabled:true,bridge:f.bridge,now:()=>100,catalog,
   authorizeInstallation:async()=>{if(failMembership)throw Error('synthetic unavailable');return member?claim:null;},
   verifySignedEntitlement:async()=>{if(failVerifier)throw Error('synthetic unavailable');return claim;}});
 const request={bearer:'synthetic',installationId:'registered-device',signedEntitlement:'synthetic'};
 assert.equal((await gate(request)).onlinePlan,true);
 member=false;assert.equal((await gate(request)).planId,'free_offline');
 member=true;catalog.set('fixture',{enabled:false,features:['FIXTURE']});
 assert.equal((await gate(request)).planId,'free_offline');
 catalog.set('fixture',{enabled:true,features:['FIXTURE']});failMembership=true;
 assert.equal((await gate(request)).planId,'free_offline');
 failMembership=false;failVerifier=true;
 assert.equal((await gate(request)).planId,'free_offline');
 failVerifier=false;assert.equal((await gate(request)).onlinePlan,true);
 assert.deepEqual([...f.rows],before);
});
test('lease provider failure and malformed installation do not reach membership or grants',async()=>{
 let downstream=0;
 const gate=createPosOnlinePlanGate({enabled:true,
   bridge:{projectId:'cave-pos',sessionLease:async()=>{throw Error('synthetic offline');}},
   authorizeInstallation:async()=>{downstream++;return claim;},
   verifySignedEntitlement:async()=>{downstream++;return claim;}});
 for(const installationId of ['device','../foreign','', 'x'.repeat(129)])
   assert.equal((await gate({bearer:'synthetic',installationId,signedEntitlement:'synthetic'})).planId,'free_offline');
 assert.equal(downstream,0);
});
