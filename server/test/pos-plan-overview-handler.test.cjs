'use strict';
const {test}=require('node:test');const assert=require('node:assert/strict');
const {createPosPlanOverviewHandler}=require('../pos-plan-overview-handler.cjs');
function setup(overrides={}){
 const calls=[];let clock=1000;
 const req={method:'POST',headers:{'content-type':'application/json','x-cave-request':'1',authorization:'Bearer fake'},body:{installationId:'test-installation'},rateLimitKey:'trusted-key'};
 const config={enabled:true,productOrigin:'https://pos.example.test',now:()=>clock,
 rateLimit:async k=>calls.push(k),sessionLease:async()=>({projectId:'cave-pos',productUid:'user',expiresAt:10000}),
 authorizeInstallation:async x=>{calls.push(x);return{organizationId:'org',branchId:'branch',registerId:'register'};},
 readOverview:async x=>{calls.push(x);return{catalog:[{id:'test',nameEn:'Test',nameAr:'اختبار',descriptionEn:'Test only',descriptionAr:'اختبار فقط'}],activePlanId:'test',expiresAt:9000};},...overrides};
 return {run:createPosPlanOverviewHandler(config),req,calls,setClock:x=>clock=x};
}
test('off by default no dependencies called',async()=>{const s=setup({enabled:false});assert.equal((await s.run(s.req)).status,503);assert.deepEqual(s.calls,[]);});
test('authenticated display only, scope from membership, bounded freshness',async()=>{const s=setup();const r=await s.run(s.req);assert.equal(r.status,200);assert.equal(r.body.validUntil,9000);assert.equal(r.headers['Cache-Control'],'no-store');assert.deepEqual(s.calls[2].scope,{organizationId:'org',branchId:'branch',registerId:'register'});assert.equal(r.body.features,undefined);});
test('reject caller scope/plan and invalid origin or credentials before reading',async()=>{for(const modify of [r=>r.body.planId='test',r=>r.headers.origin='https://evil.test',r=>delete r.headers.authorization]){const s=setup();modify(s.req);assert.notEqual((await s.run(s.req)).status,200);assert.deepEqual(s.calls,[]);}});
test('foreign identity or denied installation never reads overview',async()=>{for(const override of [{sessionLease:async()=>({projectId:'shops',productUid:'user',expiresAt:9000})},{authorizeInstallation:async()=>null}]){const s=setup({...override,readOverview:async()=>assert.fail('read')});assert.notEqual((await s.run(s.req)).status,200);}});
test('expired in-flight session cannot display status',async()=>{let s;s=setup({readOverview:async()=>{s.setClock(11000);return{catalog:[]};}});assert.equal((await s.run(s.req)).status,401);});
test('invalid trusted reader data denied, errors sanitized',async()=>{for(const value of [{catalog:[],activePlanId:'other',expiresAt:9000},{catalog:[],expiresAt:9000},{catalog:[],activePlanId:'free_offline',expiresAt:9000}]){const s=setup({readOverview:async()=>value});assert.deepEqual((await s.run(s.req)).body,{error:{code:'pos_online_not_available'}});}});
test('free status has no paid activation and snapshot strips extra keys',async()=>{const s=setup({readOverview:async()=>({catalog:[],secret:'never'})});const r=await s.run(s.req);assert.equal(r.status,200);assert.equal(r.body.activePlanId,null);assert.equal(r.body.secret,undefined);assert.equal(r.body.validUntil,10000);});
test('legacy Shops origin disabled and rate limiter fails closed',async()=>{for(const x of [{productOrigin:'https://shops.cave.technology'},{rateLimit:async()=>{throw Error('private');}}]){const s=setup(x);assert.equal((await s.run(s.req)).status,503);}});
test('initial admission bounds freshness even while lease remains valid',async()=>{
 let s;s=setup({sessionLease:async()=>({projectId:'cave-pos',productUid:'user',expiresAt:1000000}),readOverview:async()=>{s.setClock(62000);return{catalog:[]};}});
 assert.equal((await s.run(s.req)).status,401);
});
test('slow reader cannot extend initial freshness window',async()=>{
 let s;s=setup({sessionLease:async()=>({projectId:'cave-pos',productUid:'user',expiresAt:1000000}),readOverview:async()=>{s.setClock(30000);return{catalog:[]};}});
 assert.equal((await s.run(s.req)).body.validUntil,61000);
});
test('post-reader revocation, identity change and scope reassignment denied',async()=>{
 for(const kind of ['identity','membership','scope']){let n=0,m=0;
 const s=setup({sessionLease:async()=>({projectId:'cave-pos',productUid:++n>1&&kind==='identity'?'other':'user',expiresAt:10000}),
 authorizeInstallation:async()=>++m>1&&kind==='membership'?null:{organizationId:'org',branchId:'branch',registerId:m>1&&kind==='scope'?'other':'register'}});
 assert.notEqual((await s.run(s.req)).status,200);}
});
test('deadline returns sanitized unavailable and ignores late dependency',async()=>{
 let finish,reads=0;const s=setup({requestTimeoutMs:5,sessionLease:()=>new Promise(r=>finish=r),readOverview:async()=>{reads++;return{catalog:[]};}});
 assert.equal((await s.run(s.req)).status,503);finish({projectId:'cave-pos',productUid:'user',expiresAt:10000});
 await new Promise(r=>setImmediate(r));assert.equal(reads,0);
});
test('bearer and installation captured before async limiter',async()=>{
 let s;const seen=[];s=setup({rateLimit:async()=>{s.req.headers.authorization='Bearer changed';s.req.body.installationId='changed';},sessionLease:async token=>{seen.push(token);return{projectId:'cave-pos',productUid:'user',expiresAt:10000};},readOverview:async x=>{assert.equal(x.installationId,'test-installation');return{catalog:[]};}});
 assert.equal((await s.run(s.req)).status,200);assert.deepEqual(seen,['fake','fake']);
});
