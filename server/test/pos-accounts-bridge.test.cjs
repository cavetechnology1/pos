'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createPosAccountsBridge, composePosNativeHandler } = require('../pos-accounts-bridge.cjs');
const { CLIENT_ID } = require('../pos-native-handler.cjs');
function fixture(overrides = {}) {
  const time=Date.now(), sessionId='s'.repeat(43);
  const rows=new Map([['accountAdmission/u',{state:'central-managed',centralUid:'central',epoch:1}],
    ['sales/real-preserved',{amount:5}],['profiles/central-not-owned',{name:'unchanged'}]]);
  let tail=Promise.resolve();
  const store={atomic: callback=>{
    const operation=tail.then(async()=>{
      const next=new Map(rows);
      const result=await callback({get:async key=>next.get(key),set:(key,value)=>next.set(key,value)});
      rows.clear();for(const [k,v]of next)rows.set(k,v);return result;
    });tail=operation.catch(()=>{});return operation;
  }};
  const grant={projectId:'cave-pos',productUid:'u',centralUid:'central',epoch:1,authTime:Math.floor(time/1000),
    sessionId,centralSessionId:'c'.repeat(43),expiresAt:time+60000,mfa:false};
  const token={uid:'u',aud:'cave-pos',iss:'https://securetoken.google.com/cave-pos',
    firebase:{sign_in_provider:'custom'},cave_sid:sessionId,cave_epoch:1,exp:Math.floor(time/1000)+3600};
  let minted=0; const calls=[];
  const auth={getUser:async()=>({uid:'u',disabled:false}),
    createCustomToken:async()=>{minted++;return 'synthetic';},
    verifyIdToken:async(bearer,revoked)=>{assert.equal(revoked,true);return token;}};
  const options={enabled:true,projectId:'cave-pos',now:()=>time,auth,store,
    backchannel:{post:async(path,body)=>{calls.push({path,body});return grant;}},...overrides};
  return {bridge:createPosAccountsBridge(options),rows,grant,token,auth,calls,sessionId,options,
    minted:()=>minted};
}
const input=()=>({clientId:CLIENT_ID,code:'x'.repeat(43),verifier:'v'.repeat(43),
  redirectUri:'http://127.0.0.1:12345/cave/callback'});
test('disabled/wrong project cannot redeem or mint', async()=>{
  for(const overrides of [{enabled:false},{projectId:'cave-shops'}]){
    const f=fixture(overrides);await assert.rejects(f.bridge.nativeExchange(input()));
    assert.equal(f.calls.length,0);assert.equal(f.minted(),0);
  }
});
test('central code becomes POS session without business or profile changes',async()=>{
  const f=fixture();const before=[...f.rows];
  assert.equal((await f.bridge.nativeExchange(input())).productUid,'u');
  assert.equal(f.calls[0].body.clientId,CLIENT_ID);assert.equal(f.minted(),1);
  assert.equal((await f.bridge.sessionLease('synthetic')).projectId,'cave-pos');
  for(const [k,v]of before)assert.deepEqual(f.rows.get(k),v);
});
test('wrong-project or stale grant cannot mint',async()=>{
  for(const change of [{projectId:'cave-shops'},{expiresAt:0},{epoch:2},{centralUid:'other'}]){
    const f=fixture();Object.assign(f.grant,change);
    await assert.rejects(f.bridge.nativeExchange(input()));assert.equal(f.minted(),0);
  }
});
test('concurrent replay creates exactly one session/token',async()=>{
  const f=fixture();const results=await Promise.allSettled([
    f.bridge.nativeExchange(input()),f.bridge.nativeExchange(input())]);
  assert.equal(results.filter(r=>r.status==='fulfilled').length,1);assert.equal(f.minted(),1);
});
test('retired admission, revoked session and foreign token deny lease',async()=>{
  for(const mutate of [f=>f.rows.set('accountAdmission/u',{state:'retired',centralUid:'central',epoch:1}),
    f=>f.rows.set(`caveSessions/${f.sessionId}`,{...f.rows.get(`caveSessions/${f.sessionId}`),revokedAt:1}),
    f=>{f.token.aud='cave-shops';}]){
    const f=fixture();await f.bridge.nativeExchange(input());mutate(f);
    await assert.rejects(f.bridge.sessionLease('synthetic'));
    assert.deepEqual(f.rows.get('sales/real-preserved'),{amount:5});
  }
});
test('logout is idempotent and preserves business data',async()=>{
  const f=fixture();await f.bridge.nativeExchange(input());await f.bridge.logout('synthetic');
  await f.bridge.logout('synthetic');await assert.rejects(f.bridge.sessionLease('synthetic'));
  assert.deepEqual(f.rows.get('sales/real-preserved'),{amount:5});
});
test('token mint failure consumes session and cannot replay',async()=>{
  const f=fixture();f.auth.createCustomToken=async()=>{throw Error('provider');};
  await assert.rejects(f.bridge.nativeExchange(input()));
  assert.notEqual(f.rows.get(`caveSessions/${f.sessionId}`).revokedAt,null);
  await assert.rejects(f.bridge.nativeExchange(input()));
});

test('composed transport exchanges, leases and logs out fake POS identity', async()=>{
  const f=fixture();const handler=composePosNativeHandler({...f.options,
    productOrigin:'https://pos.example.test',rateLimit:async()=>{}});
  const base={method:'POST',headers:{'content-type':'application/json','x-cave-request':'1'},rateLimitKey:'fake'};
  assert.equal((await handler({...base,action:'native-exchange',body:input()})).status,200);
  const request={...base,headers:{...base.headers,authorization:'Bearer synthetic'},body:{}};
  assert.equal((await handler({...request,action:'session'})).status,200);
  assert.equal((await handler({...request,action:'logout'})).status,200);
  assert.equal((await handler({...request,action:'session'})).status,503);
  assert.deepEqual(f.rows.get('sales/real-preserved'),{amount:5});
});

test('canonical new-central epoch zero can exchange and lease, then revokes',async()=>{
  const f=fixture();f.grant.epoch=0;f.token.cave_epoch=0;
  f.rows.set('accountAdmission/u',{state:'central-managed',centralUid:'central',epoch:0});
  const before=[...f.rows];
  assert.equal((await f.bridge.nativeExchange(input())).productUid,'u');
  assert.equal((await f.bridge.sessionLease('synthetic')).productUid,'u');
  for(const[k,v]of before)assert.deepEqual(f.rows.get(k),v);
  f.rows.set('accountAdmission/u',{state:'revoking',centralUid:'central',epoch:1});
  await assert.rejects(f.bridge.sessionLease('synthetic'));
  await assert.rejects(f.bridge.nativeExchange(input()));
  assert.equal(f.minted(),1);
});
test('negative/fractional/absent epochs cannot mint or admit even matching records',async()=>{
  for(const epoch of [-1,0.5,undefined,NaN]){
    const f=fixture();f.grant.epoch=epoch;
    f.rows.set('accountAdmission/u',{state:'central-managed',centralUid:'central',epoch});
    await assert.rejects(f.bridge.nativeExchange(input()));assert.equal(f.minted(),0);
    f.token.cave_epoch=epoch;
    f.rows.set(`caveSessions/${f.sessionId}`,{productUid:'u',centralUid:'central',brokerClientId:CLIENT_ID,epoch,revokedAt:null,expiresAt:Date.now()+60000});
    await assert.rejects(f.bridge.sessionLease('synthetic'));
  }
});
