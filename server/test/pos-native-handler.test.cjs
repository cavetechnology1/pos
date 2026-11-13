'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createPosNativeHandler, CLIENT_ID } = require('../pos-native-handler.cjs');
const request = () => ({ method: 'POST', action: 'native-exchange', rateLimitKey: 'fake-peer',
  headers: { 'x-cave-request': '1', 'content-type': 'application/json' }, body: {
    clientId: CLIENT_ID, code: 'c'.repeat(43), verifier: 'v'.repeat(43),
    redirectUri: 'http://127.0.0.1:12345/cave/callback',
  } });
function fixture(extra = {}) {
  const calls = [];
  const handler = createPosNativeHandler({ enabled: true, productOrigin: 'https://pos.example.test',
    bridge: { projectId: 'cave-pos', clientId: CLIENT_ID, nativeExchange: async body => { calls.push(body); return { customToken: 'fake', productUid: 'pos-user' }; } },
    sessionLease: async () => ({ projectId: 'cave-pos', productUid: 'pos-user', expiresAt: Date.now() + 60000 }),
    rateLimit: async () => {}, ...extra });
  return { handler, calls };
}
test('disabled transport has no bridge side effects', async () => {
  const {handler, calls} = fixture({ enabled: false });
  assert.equal((await handler(request())).status, 503); assert.equal(calls.length, 0);
});
test('valid fixed POS client delegates only to injected central bridge', async () => {
  const {handler, calls} = fixture(); const result = await handler(request());
  assert.equal(result.status, 200); assert.equal(calls[0].clientId, CLIENT_ID);
  assert.equal(result.headers['Cache-Control'], 'no-store');
});
test('wrong client, injected fields and non-loopback redirect cannot redeem', async () => {
  for (const patch of [{clientId: 'cave-pos-desktop'}, {shopId: 'foreign'},
    {redirectUri: 'https://evil.example/cave/callback'}, {redirectUri: 'http://127.0.0.1:12345/cave/callback?secret=x'}]) {
    const {handler, calls} = fixture(); const req = request(); Object.assign(req.body, patch);
    assert.equal((await handler(req)).status, 400); assert.equal(calls.length, 0);
  }
});
test('cross-origin request and missing dependencies fail closed', async () => {
  const {handler, calls} = fixture(); const req = request(); req.headers.origin = 'https://evil.example';
  assert.equal((await handler(req)).status, 403); assert.equal(calls.length, 0);
  assert.equal((await fixture({ rateLimit: undefined }).handler(request())).status, 503);
});
test('session cannot admit a Shops or expired lease', async () => {
  for (const lease of [{projectId:'cave-shops', productUid:'u', expiresAt:Date.now()+60000},
    {projectId:'cave-pos', productUid:'u', expiresAt:0}]) {
    const {handler} = fixture({sessionLease:async()=>lease});
    const req = request(); req.action='session'; req.body={}; req.headers.authorization='Bearer synthetic';
    assert.equal((await handler(req)).status, 401);
  }
});
test('provider errors never expose tokens', async () => {
  const {handler} = fixture({bridge:{projectId:'cave-pos',clientId:CLIENT_ID,nativeExchange:async()=>{throw Error('secret-token');}}});
  assert.equal(JSON.stringify(await handler(request())).includes('secret-token'), false);
});

test('malformed/legacy origins and wrong bridge binding fail closed', async () => {
  for (const productOrigin of ['https://', 'https://shops.cave.technology',
    'https://shops.cave.technology.', 'https://pos.example.test/path',
    'https://user:secret@pos.example.test']) {
    const {handler,calls} = fixture({productOrigin});
    assert.equal((await handler(request())).status,503); assert.equal(calls.length,0);
  }
  for (const binding of [{projectId:'cave-shops',clientId:CLIENT_ID},
    {projectId:'cave-pos',clientId:'cave-pos-desktop'}]) {
    let called=false;
    const {handler}=fixture({bridge:{...binding,nativeExchange:async()=>{called=true;}}});
    assert.equal((await handler(request())).status,503); assert.equal(called,false);
  }
});
test('successful replies whitelist fields, never internal metadata', async()=>{
  const {handler}=fixture({bridge:{projectId:'cave-pos',clientId:CLIENT_ID,
    nativeExchange:async()=>({customToken:'synthetic',productUid:'u',internalSecret:'never-send'})},
    sessionLease:async()=>({projectId:'cave-pos',productUid:'u',expiresAt:Date.now()+60000,internalSecret:'never-send'})});
  assert.deepEqual(Object.keys((await handler(request())).body).sort(), ['customToken','productUid']);
  const req=request();req.action='session';req.body={};req.headers.authorization='Bearer synthetic';
  assert.deepEqual(Object.keys((await handler(req)).body).sort(), ['expiresAt','productUid','projectId']);
  assert.equal(JSON.stringify(await handler(req)).includes('never-send'),false);
});
