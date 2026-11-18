/** Owned loopback pairing harness. Actual Cloud source + emulator persistence;
 * Accounts and Whish replies are synthetic, never provider/payment evidence. */
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {createInterface} from 'node:readline';
import {createRequire} from 'node:module';
import {readFileSync} from 'node:fs';
import {resolve,isAbsolute} from 'node:path';
import {pathToFileURL} from 'node:url';
import {execFileSync} from 'node:child_process';
import {createHash,randomUUID} from 'node:crypto';

const cloud=process.argv[2],sdk=process.env.CLOUD_TEST_ADMIN_SDK,host=process.env.CLOUD_TEST_FIRESTORE_HOST;
if(!cloud||!isAbsolute(cloud)||!sdk||!isAbsolute(sdk)||host!=='127.0.0.1:8799')throw Error('explicit_cloud_source_sdk_and_loopback_required');
const manifest=JSON.parse(readFileSync(resolve(sdk,'package.json'),'utf8'));
if(manifest.name!=='firebase-admin'||manifest.version!=='13.10.0')throw Error('reviewed_installed_sdk_required');
const sourceCommit=execFileSync('git',['-C',cloud,'rev-parse','HEAD'],{encoding:'utf8'}).trim();
const tracked=['src/native-catalog-application.ts','src/native-workspace.ts','src/native-commercial-commands.ts','src/product-catalog.ts','src/subscription-management.ts','src/paid-purchase-retention.ts','src/payment-management.ts','src/payment-settlement.ts','adapters/native-runtime.mjs','adapters/commercial-service-factory.mjs','adapters/commercial-runtime.mjs','adapters/whish-provider.mjs','adapters/whish-settlement-verifier.mjs'];
const digest=()=>createHash('sha256').update(JSON.stringify(tracked.map(name=>[name,createHash('sha256').update(readFileSync(resolve(cloud,name))).digest('hex')]))).digest('hex');
const sourceDigest=digest();
const sourceWorktreeClean=execFileSync('git',['-C',cloud,'status','--porcelain','--untracked-files=normal'],{encoding:'utf8'}).trim()==='';
if(!sourceWorktreeClean)throw Error('clean_cloud_source_required_'+sourceCommit+'_'+sourceDigest);
const load=path=>import(pathToFileURL(resolve(cloud,path)).href);
const [{createNativeRuntime},{createCommercialServiceFactory},{whishCredentialBinding},{ProductCatalog},{BillingPolicies},{createNodeHttpHandler}]=await Promise.all([
 load('adapters/native-runtime.mjs'),load('adapters/commercial-service-factory.mjs'),load('adapters/whish-provider.mjs'),load('src/product-catalog.ts'),load('src/billing-policy.ts'),load('adapters/node-http.mjs'),
]);
process.env.FIRESTORE_EMULATOR_HOST=host;
const require=createRequire(resolve(sdk,'package.json')),{Firestore}=require('firebase-admin/firestore');
const database=new Firestore({projectId:'demo-cave-cloud-pos-pairing',host,ssl:false});
const namespace='cloud_tenant_sets/pos_pairing_'+randomUUID().replaceAll('-','');
let now=Date.UTC(2026,0,31,10),revoked=false,loseAction=null,unknownNext=false,creates=0,lookups=0;
const actions=[],externalStatuses=new Map(),created=new Set();
const tokens={owner:'o'.repeat(43),viewer:'v'.repeat(43),outsider:'f'.repeat(43),admin:'a'.repeat(43)};
const identity={actor:async auth=>{if(!Object.hasOwn(tokens,auth))throw Error('unauthenticated');return{subject:auth};}};
await database.runTransaction(async tx=>{
 tx.create(database.doc(namespace+'/authorities/current'),{schema:1,admins:['admin']});
 tx.create(database.doc(namespace+'/organizations/org'),{schema:2,organization:'org',name:'Synthetic pairing organization',revision:0,members:{owner:'owner',viewer:'viewer'},invitations:{}});
 tx.create(database.doc(namespace+'/organizations/foreign'),{schema:2,organization:'foreign',name:'Other synthetic organization',revision:0,members:{outsider:'owner'},invitations:{}});
});
const catalog=new ProductCatalog(database,identity,namespace,{indexSubscriptions:true}),policies=new BillingPolicies({sdk:database,identity,namespace});
for(const product of ['pos','restaurants']){
 await catalog.publish('admin',{expectedRevision:0,release:{product,name:'Synthetic '+product,revision:1,capabilities:[{id:'online_reports',kind:'feature',unit:null},{id:'cloud_installations',kind:'quantity',unit:'installation'}],plans:[{id:'standard',name:'Synthetic Standard',audience:{kind:'public'},price:{amount:1234,currency:'USD',exponent:2},billing:'monthly',features:['online_reports'],limits:{cloud_installations:2}}]}});
 await policies.save('admin',{acknowledged:true,expectedRevision:0,policy:{product,revision:1,checkoutMinutes:30,oneTimeDays:null}});
}
const merchant='pairing_'+randomUUID().replaceAll('-',''),environment='production';
const credentials={channel:'synthetic-pairing-channel',secret:'synthetic-pairing-secret',websiteUrl:'cloud.fixture.test'};
const contract={schema:1,provider:'whish',environment,merchant,revision:'synthetic_pairing_contract',credentialBinding:whishCredentialBinding({environment,merchant,...credentials}),authentication:'merchant-channel-secret-over-https',creationBinding:'accepted-exact-request',referenceBinding:'immutable-merchant-external-id-currency',settledMeaning:'successful-collection-is-settled',currencyExponents:{USD:2}};
const contractRef=database.doc(namespace+'/whishMerchantContracts/'+merchant);
await contractRef.create(contract);
const factory=createCommercialServiceFactory({whish:{enabled:true,environment,merchant,currencyExponents:{USD:2},checkoutOrigins:['https://pay.whish.money'],credentials:async()=>credentials,readMerchantContract:async()=>(await contractRef.get()).data(),readMerchantContractInTransaction:async tx=>(await tx.get(contractRef)).data(),callbacks:{successCallbackUrl:'https://cloud.fixture.test/success',failureCallbackUrl:'https://cloud.fixture.test/failure',successRedirectUrl:'https://cloud.fixture.test/paid',failureRedirectUrl:'https://cloud.fixture.test/unpaid'},fetch:async(url,options)=>{
 assert.equal(options.method,'POST');assert.equal(options.headers.channel,credentials.channel);assert.equal(options.headers.secret,credentials.secret);
 const body=JSON.parse(options.body),external=String(body.externalId);
 if(url==='https://api.whish.money/itel-service/api/payment/whish'){
  creates++;assert.equal(created.has(external),false,'duplicate provider dispatch');created.add(external);externalStatuses.set(external,'pending');
  if(unknownNext){unknownNext=false;throw Error('synthetic_provider_reply_lost');}
  return Response.json({status:true,data:{collectUrl:'https://pay.whish.money/checkout/synthetic_'+external}});
 }
 assert.equal(url,'https://api.whish.money/itel-service/api/payment/collect/status');lookups++;
 return Response.json({status:created.has(external),data:{collectStatus:externalStatuses.get(external)??'pending'}});
}}});
const global=factory({database,identity,namespace,clock:()=>now});
for(const [organization,actor,instance,subscription,order,product]of[
 ['org','owner','other_install','other_subscription','other_order','pos'],
 ['foreign','outsider','foreign_install','foreign_subscription','foreign_order','pos'],
 ['org','owner','restaurant_install','restaurant_subscription','restaurant_order','restaurants'],
]){
 await catalog.accept(actor,{organization,product,instance,subscription,plan:'standard',revision:1});
 await global.payments.prepare(actor,{organization,subscription,order,acknowledged:true});
}
const config={project:'cave-cloud-34d0f',namespace,accountsOrigin:'https://accounts.cave.technology',accountsAudience:'https://api-lxyx45ck5a-uc.a.run.app',host:'pos-pairing.run.app'};
const app=createNativeRuntime({enabled:true,config,database,admit:async()=>true,clock:()=>now,commercial:{createServices:factory,paidEntitlements:true},tokenProvider:async audience=>{assert.equal(audience,config.accountsAudience);return'synthetic.workload.token';},fetch:async(url,options)=>{
 assert.equal(url,config.accountsOrigin+'/api/internal/native-cloud/session-admission-v1');assert.equal(options.headers.Authorization,'Bearer synthetic.workload.token');
 const input=JSON.parse(options.body),subject=Object.keys(tokens).find(key=>tokens[key]===input.token);
 const product=input.clientId==='cave-pos-native'?'pos':input.clientId==='cave-restaurants-native'?'restaurants':null;
 assert(product);assert.equal(input.audience,'https://cloud.cave.technology');
 if(revoked||!subject)return Response.json({active:false});
 return Response.json({active:true,issuer:config.accountsOrigin,audience:input.audience,clientId:input.clientId,product,subject,session:'s'.repeat(43),issuedAt:Date.UTC(2026,0,1),expiresAt:Date.UTC(2027,0,1),checkedAt:now,requestNonce:input.requestNonce,tokenDigest:createHash('sha256').update(input.token).digest('hex')});
}});
// Any missing injected transport is forbidden; Firestore uses the explicitly
// configured local SDK/gRPC channel, not global fetch.
globalThis.fetch=async()=>{throw Error('external_network_forbidden');};
let handler;
const server=createServer({maxHeaderSize:16384},(req,res)=>handler(req,res));
await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(0,'127.0.0.1',resolve);});
const port=server.address().port;
handler=createNodeHttpHandler({host:'127.0.0.1:'+port,application:{handle:async request=>{
 let command;try{command=JSON.parse(request.body);}catch{}
 if(command?.action)actions.push({action:command.action,product:command.product,organization:command.organization,instance:command.instance,order:command.order??null});
 const result=await app.handle({...request,headers:{...request.headers,host:config.host}});
 if(result.status===200&&command?.action===loseAction){loseAction=null;return{status:503,headers:{'Content-Type':'application/json','Cache-Control':'no-store'},body:{error:'synthetic_reply_lost',retrySameKey:true}};}
 const names={'content-type':'Content-Type','cache-control':'Cache-Control','x-content-type-options':'X-Content-Type-Options','referrer-policy':'Referrer-Policy'};
 return{...result,headers:Object.fromEntries(Object.entries(result.headers).map(([name,value])=>[names[name]??name,value]))};
}}});
const lines=createInterface({input:process.stdin});
let tail=Promise.resolve(),closing=false;
async function control(c){
 switch(c.op){
  case'lose':if(!['payment.prepare','payment.prepareRenewal','payment.checkout','subscription.mutate'].includes(c.action))throw Error('invalid_control');loseAction=c.action;return{};
  case'unknownNext':unknownNext=true;return{};
  case'provider':{
   if(!['pending','success','failed'].includes(c.status)||!/^[-A-Za-z0-9_]{1,80}$/.test(c.order))throw Error('invalid_control');
   const record=(await database.doc(namespace+'/whishProviderCheckouts/'+c.order).get()).data();if(!record)throw Error('missing_checkout');externalStatuses.set(record.intent.externalId,c.status);return{};
  }
  case'advance':if(!Number.isSafeInteger(c.now)||c.now<now||c.now>Date.UTC(2026,11,1))throw Error('invalid_control');now=c.now;return{now};
  case'role':if(!['owner','viewer'].includes(c.role))throw Error('invalid_control');await database.doc(namespace+'/organizations/org').update({'members.owner':c.role});return{};
  case'revoke':revoked=true;return{};
  case'stats':return{creates,lookups,actions,orders:(await database.collection(namespace+'/paidPurchaseOrders').get()).size,receipts:(await database.collection(namespace+'/paidVerifiedReceipts').get()).size};
  case'shutdown':assert.equal(digest(),sourceDigest,'Cloud source changed during pairing');assert.equal(execFileSync('git',['-C',cloud,'rev-parse','HEAD'],{encoding:'utf8'}).trim(),sourceCommit);assert.equal(execFileSync('git',['-C',cloud,'status','--porcelain','--untracked-files=normal'],{encoding:'utf8'}).trim(),'');closing=true;server.closeAllConnections();await new Promise(resolve=>server.close(resolve));await database.terminate();lines.close();return{sourceCommit,sourceDigest,sourceWorktreeClean};
  default:throw Error('invalid_control');
 }
}
lines.on('line',line=>{tail=tail.then(async()=>{let c;try{if(line.length>8192)throw Error('invalid_control');c=JSON.parse(line);const result=await control(c);process.stdout.write(JSON.stringify({id:c.id,result})+'\n');if(closing)process.exitCode=0;}catch(error){process.stdout.write(JSON.stringify({id:c?.id??null,error:error.message})+'\n');}});});
process.stdout.write(JSON.stringify({type:'ready',port,sourceCommit,sourceDigest,sourceWorktreeClean,now,namespace,tokens,scope:{organization:'org',product:'pos',instance:'primary_install'}})+'\n');
process.on('SIGTERM',async()=>{server.closeAllConnections();server.close();await database.terminate();process.exit(0);});
