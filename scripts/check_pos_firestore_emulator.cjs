'use strict';
// Explicit opt-in local emulator only. Never discovers credentials or live hosts.
const assert=require('node:assert/strict');
const {randomUUID,generateKeyPairSync,sign}=require('node:crypto');
const host=process.env.FIRESTORE_EMULATOR_HOST;
if(host!=='127.0.0.1:18089' || !process.env.POS_FIREBASE_ADMIN_PATH)
 throw Error('Set explicit local emulator host and installed Admin SDK path');
const {createRequire}=require('node:module');
const installedRequire=createRequire(require.resolve(process.env.POS_FIREBASE_ADMIN_PATH));
const {Firestore}=installedRequire('@google-cloud/firestore');
const {createPosFirestoreStore}=require('../server/pos-firestore-store.cjs');
const {createPosRetirementHandler}=require('../server/pos-access-retirement.cjs');
const {createPosAccountsBridge}=require('../server/pos-accounts-bridge.cjs');
const {createPosOnlinePlanGate}=require('../server/pos-online-plan-gate.cjs');
const {CLIENT_ID}=require('../server/pos-native-handler.cjs');
const {createPosFirestoreMembershipStore}=require('../server/pos-firestore-membership-store.cjs');
const {createPosInstallationAuthorizer}=require('../server/pos-installation-authorizer.cjs');
const {createPosCurrentEntitlementPredicate}=require('../server/pos-current-entitlement.cjs');
const {createPosFirestoreEntitlementStore}=require('../server/pos-firestore-entitlement-store.cjs');
const {createPosEntitlementVerifier}=require('../server/pos-entitlement-signature.cjs');
const {createPosPlanCatalog}=require('../server/pos-plan-catalog.cjs');
const {createPosEntitlementIssuer}=require('../server/pos-entitlement-issuer.cjs');
const {createPosFirestoreIssuanceStore}=require('../server/pos-firestore-issuance-store.cjs');
const {createPosFirestoreOperatorStore}=require('../server/pos-firestore-operator-store.cjs');
const {createPosSaasService}=require('../server/pos-saas-service.cjs');
const {createPosApprovalCreator}=require('../server/pos-approval-creator.cjs');
const {createPosFirestoreApprovalStore}=require('../server/pos-firestore-approval-store.cjs');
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
 // Real emulator persistence, fake Accounts/Auth/verifier: no live provider.
 const time=Date.now(),newSession=()=>randomUUID().replaceAll('-','').padEnd(43,'s');
 let sid=newSession(),minted=0,failMint=false;
 const bridge=createPosAccountsBridge({enabled:true,projectId:'cave-pos',store,
  backchannel:{post:async()=>({projectId:'cave-pos',productUid:uid,centralUid:uid,
   epoch:1,sessionId:sid,centralSessionId:'c'.repeat(43),authTime:Math.floor(time/1000),
   expiresAt:time+60000,mfa:false})},
  auth:{getUser:async()=>({uid,disabled:false}),createCustomToken:async()=>{minted++;if(failMint)throw Error('synthetic mint failure');return 'fake-custom';},
   verifyIdToken:async()=>({uid,aud:'cave-pos',iss:'https://securetoken.google.com/cave-pos',
    firebase:{sign_in_provider:'custom'},cave_sid:sid,cave_epoch:1,exp:Math.floor(time/1000)+3600})}});
 const exchange={clientId:CLIENT_ID,code:'x'.repeat(43),verifier:'v'.repeat(43),redirectUri:'http://127.0.0.1:12345/cave/callback'};
 assert.equal((await bridge.nativeExchange(exchange)).productUid,uid);
 await assert.rejects(bridge.nativeExchange(exchange));assert.equal(minted,1);
 assert.equal((await bridge.sessionLease('fake')).productUid,uid);
 const scope={organizationId:'fixture-org',branchId:'fixture-branch',registerId:'fixture-register'};
 const active={projectId:'cave-pos',state:'active',revokedAt:null};
 const membershipPath=`posMemberships/${scope.organizationId}/users/${uid}`;
 const membership={...active,productUid:uid,organizationId:scope.organizationId,allowedRegisterIds:[scope.registerId]};
 await db.doc('posInstallations/fixture-device').set({...active,...scope,installationId:'fixture-device'});
 await db.doc(`posOrganizations/${scope.organizationId}`).set({...active,organizationId:scope.organizationId});
 await db.doc(`posBranches/${scope.branchId}`).set({...active,branchId:scope.branchId,organizationId:scope.organizationId});
 await db.doc(`posRegisters/${scope.registerId}`).set({...active,...scope,installationId:'fixture-device'});
 await db.doc(membershipPath).set(membership);
 const membershipStore=createPosFirestoreMembershipStore({enabled:true,firestore:db});
 const authorizeInstallation=createPosInstallationAuthorizer({enabled:true,projectId:'cave-pos',store:membershipStore});
 const claim={...scope,projectId:'cave-pos',kind:'pos-plan',planId:'fixture-plan',entitlementId:'fixture-entitlement',revision:1,validFrom:time-1,expiresAt:time+60000};
 const entitlementPath='posEntitlements/fixture-entitlement';
 await db.doc(entitlementPath).set({...claim,state:'active',revokedAt:null});
 const keys=generateKeyPairSync('rsa',{modulusLength:2048});
 const encoded=Buffer.from(JSON.stringify(claim)).toString('base64url');
 const signed=encoded+'.'+sign('RSA-SHA256',Buffer.from(encoded),keys.privateKey).toString('base64url');
 const predicate=createPosCurrentEntitlementPredicate({enabled:true,projectId:'cave-pos',
  store:createPosFirestoreEntitlementStore({enabled:true,firestore:db})});
 const gate=createPosOnlinePlanGate({enabled:true,bridge,authorizeInstallation,
  catalog:createPosPlanCatalog({enabled:true,projectId:'cave-pos',plans:[{planId:'fixture-plan',enabled:true,features:['FIXTURE_ONLY']}]}),
  verifySignedEntitlement:createPosEntitlementVerifier({publicKey:keys.publicKey.export({type:'spki',format:'pem'}),verifyCurrentEntitlement:predicate})});
 const planRequest={bearer:'fake',installationId:'fixture-device',signedEntitlement:signed};
 assert.equal((await gate(planRequest)).onlinePlan,true);
 assert.equal((await gate({...planRequest,installationId:'foreign-device'})).planId,'free_offline');
 await db.doc(membershipPath).set({...membership,state:'revoked',revokedAt:time});
 assert.equal((await gate(planRequest)).planId,'free_offline');
 await db.doc(membershipPath).set({...membership,allowedRegisterIds:[]});
 assert.equal((await gate(planRequest)).planId,'free_offline');
 await db.doc(membershipPath).set(membership);
 assert.equal((await gate(planRequest)).onlinePlan,true);
 await assert.rejects(membershipStore.readSnapshot(tx=>tx.get(business)));
 await db.doc(entitlementPath).set({...claim,state:'revoked',revokedAt:time});
 assert.equal((await gate(planRequest)).planId,'free_offline');
 await db.doc(entitlementPath).set({...claim,revision:2,state:'active',revokedAt:null});
 assert.equal((await gate(planRequest)).planId,'free_offline');
 await db.doc(entitlementPath).set({...claim,state:'active',revokedAt:null});
 assert.equal((await gate(planRequest)).onlinePlan,true);
 // Real issuance adapter: retry-safe signing, concurrent dedupe and rollback.
 const issuanceStore=createPosFirestoreIssuanceStore({enabled:true,firestore:db});
 const approval={projectId:'cave-pos',...scope,planId:'fixture-plan',operationId:'issue_'+uid,validFrom:time-1,expiresAt:time+60000};
 const issueOptions={enabled:true,projectId:'cave-pos',store:issuanceStore,
  catalog:createPosPlanCatalog({enabled:true,projectId:'cave-pos',plans:[{planId:'fixture-plan',enabled:true,features:['FIXTURE_ONLY']}]}),
  approveCommand:async()=>approval,revalidateApproval:async()=>approval,signClaim:async claim=>{const body=Buffer.from(JSON.stringify(claim)).toString('base64url');return body+'.'+sign('RSA-SHA256',Buffer.from(body),keys.privateKey).toString('base64url');}};
 const issue=createPosEntitlementIssuer(issueOptions);
 const [issuedA,issuedB]=await Promise.all([issue({}),issue({})]);
 assert.equal(issuedA.token,issuedB.token);assert.equal(issuedA.revision,1);
 assert.equal((await gate({...planRequest,signedEntitlement:issuedA.token})).onlinePlan,true);
 const renewed=await createPosEntitlementIssuer({...issueOptions,approveCommand:async()=>({...approval,operationId:'renew_'+uid,expiresAt:time+90000}),revalidateApproval:async()=>({...approval,operationId:'renew_'+uid,expiresAt:time+90000})})({});
 assert.equal(renewed.entitlementId,issuedA.entitlementId);assert.equal(renewed.revision,2);
 assert.equal((await gate({...planRequest,signedEntitlement:issuedA.token})).planId,'free_offline');
 assert.equal((await gate({...planRequest,signedEntitlement:renewed.token})).onlinePlan,true);
 await assert.rejects(issue({}));
 const before=(await db.doc(`posEntitlements/${renewed.entitlementId}`).get()).data();
 const failedOp='rollback_'+uid;
 const failingStore={projectId:'cave-pos',atomic:fn=>issuanceStore.atomic(tx=>fn({...tx,set:(path,value)=>{if(path.startsWith('posEntitlementOperations/'))throw Error('synthetic second write failure');tx.set(path,value);}}))};
 await assert.rejects(createPosEntitlementIssuer({...issueOptions,store:failingStore,approveCommand:async()=>({...approval,operationId:failedOp}),revalidateApproval:async()=>({...approval,operationId:failedOp})})({}));
 assert.deepEqual((await db.doc(`posEntitlements/${renewed.entitlementId}`).get()).data(),before);
 assert.equal((await db.doc(`posEntitlementOperations/${failedOp}`).get()).exists,false);
 await assert.rejects(issuanceStore.atomic(tx=>tx.set(business,{bad:true})));
 // Full portable service composition, with fake fresh operator principal.
 const operatorUid='operator_'+uid,approvedOp='approved_'+uid;
 const operatorRow={...active,uid:operatorUid,actions:['issue','renew'],organizationIds:[scope.organizationId]};
 const approvedRow={...approval,operationId:approvedOp,operatorUid,action:'issue',approvalExpiresAt:time+60000,state:'active',revokedAt:null};
 await db.doc(`posSaasOperators/${operatorUid}`).set(operatorRow);
 const creatorUid='creator_'+uid;
 await db.doc(`posSaasApprovers/${creatorUid}`).set({...active,uid:creatorUid,actions:['create-approval'],organizationIds:[scope.organizationId]});
 const approvalCreator=createPosApprovalCreator({enabled:true,projectId:'cave-pos',
  store:createPosFirestoreApprovalStore({enabled:true,firestore:db}),
  catalog:createPosPlanCatalog({enabled:true,projectId:'cave-pos',plans:[{planId:'fixture-plan',enabled:true,features:[]}]}),
  verifyApprover:async()=>({projectId:'cave-pos',uid:creatorUid,expiresAt:time+60000}),
  validateWindow:(c,current)=>c.expiresAt-current<=90000&&c.approvalExpiresAt-current<=90000});
 const creationRequest={...approvedRow,installationId:'fixture-device',assertion:'fake-creator'};
 const creationResults=await Promise.all([approvalCreator(creationRequest),approvalCreator(creationRequest)]);
 assert.equal(creationResults.filter(x=>!x.replayed).length,1);
 const auditRow=(await db.doc(`posSaasApprovalAudit/${approvedOp}`).get()).data();
 assert.equal(auditRow.actorUid,creatorUid);assert.equal(JSON.stringify(auditRow).includes('fake-creator'),false);
 await assert.rejects(approvalCreator({...creationRequest,expiresAt:time+70000}));
 const service=createPosSaasService({enabled:true,projectId:'cave-pos',
  plans:[{planId:'fixture-plan',enabled:true,features:['FIXTURE_ONLY']}],bridge,
  operatorStore:createPosFirestoreOperatorStore({enabled:true,firestore:db}),issuanceStore,
  entitlementStore:createPosFirestoreEntitlementStore({enabled:true,firestore:db}),membershipStore,
  verifyOperator:async assertion=>assertion==='fake-operator'?{projectId:'cave-pos',uid:operatorUid,expiresAt:time+60000}:null,
  signClaim:issueOptions.signClaim,publicKey:keys.publicKey.export({type:'spki',format:'pem'})});
 const serviceGrant=await service.issue({operationId:approvedOp,assertion:'fake-operator'});
 assert.equal((await service.resolve({...planRequest,signedEntitlement:serviceGrant.token})).onlinePlan,true);
 await assert.rejects(service.issue({operationId:approvedOp,assertion:'wrong'}));
 await db.doc(`posSaasOperators/${operatorUid}`).set({...operatorRow,state:'revoked',revokedAt:time});
 await assert.rejects(service.issue({operationId:approvedOp,assertion:'fake-operator'}));
 await db.doc(`posSaasOperators/${operatorUid}`).set(operatorRow);
 await db.doc(`posSaasApprovals/${approvedOp}`).set({...approvedRow,organizationId:'foreign'});
 await assert.rejects(service.issue({operationId:approvedOp,assertion:'fake-operator'}));
 // Deterministic concurrent revoke between initial approval and issuance txn.
 await db.doc(`posSaasApprovals/${approvedOp}`).set(approvedRow);
 for(const revokeTarget of ['operator','approval']) {
 const raceOp='race_'+revokeTarget+'_'+uid;
 const raceApproval={...approvedRow,operationId:raceOp};
 await db.doc(`posSaasOperators/${operatorUid}`).set(operatorRow);
 await db.doc(`posSaasApprovals/${raceOp}`).set(raceApproval);
 let enter,release;const entered=new Promise(r=>enter=r),released=new Promise(r=>release=r);
 const gatedStore={projectId:'cave-pos',atomic:async fn=>{enter();await released;return issuanceStore.atomic(fn);}};
 const raceService=createPosSaasService({enabled:true,projectId:'cave-pos',plans:[{planId:'fixture-plan',enabled:true,features:[]}],bridge,
  operatorStore:createPosFirestoreOperatorStore({enabled:true,firestore:db}),issuanceStore:gatedStore,
  entitlementStore:createPosFirestoreEntitlementStore({enabled:true,firestore:db}),membershipStore,
  verifyOperator:async()=>({projectId:'cave-pos',uid:operatorUid,expiresAt:time+60000}),signClaim:issueOptions.signClaim,
  publicKey:keys.publicKey.export({type:'spki',format:'pem'})});
 const raceBefore=(await db.doc(`posEntitlements/${serviceGrant.entitlementId}`).get()).data();
 const pendingRace=raceService.issue({operationId:raceOp,assertion:'fake-operator'});
 const rejectedRace=assert.rejects(pendingRace);
 await entered;
 if(revokeTarget==='operator')await db.doc(`posSaasOperators/${operatorUid}`).set({...operatorRow,state:'revoked',revokedAt:time});
 else await db.doc(`posSaasApprovals/${raceOp}`).set({...raceApproval,state:'revoked',revokedAt:time});
 release();await rejectedRace;
 assert.equal((await db.doc(`posEntitlementOperations/${raceOp}`).get()).exists,false);
 assert.deepEqual((await db.doc(`posEntitlements/${serviceGrant.entitlementId}`).get()).data(),raceBefore);
 }
 // Persisted logout is idempotent and cannot be reopened by replay.
 await bridge.logout('fake');
 const logoutRow=(await db.doc(`caveSessions/${sid}`).get()).data();
 assert.equal(typeof logoutRow.revokedAt,'number');
 await bridge.logout('fake');
 assert.deepEqual((await db.doc(`caveSessions/${sid}`).get()).data(),logoutRow);
 await assert.rejects(bridge.sessionLease('fake'));
 await assert.rejects(bridge.nativeExchange(exchange));assert.equal(minted,1);
 assert.equal((await gate(planRequest)).planId,'free_offline');
 // Mint failure consumes the grant, persists a tombstone and denies retries.
 sid=newSession();failMint=true;
 await assert.rejects(bridge.nativeExchange(exchange));
 const failedRow=(await db.doc(`caveSessions/${sid}`).get()).data();
 assert.equal(typeof failedRow.revokedAt,'number');
 await assert.rejects(bridge.nativeExchange(exchange));assert.equal(minted,2);
 assert.deepEqual((await db.doc(`caveSessions/${sid}`).get()).data(),failedRow);
 await assert.rejects(bridge.sessionLease('fake'));
 // Fake backchannel supplies a different session for the same synthetic input.
 // Tests product-session replay only, not real broker code consumption.
 sid=newSession();failMint=false;
 await bridge.nativeExchange(exchange);assert.equal(minted,3);
 assert.equal((await gate(planRequest)).onlinePlan,true);
 const handler=createPosRetirementHandler({enabled:true,projectId:'cave-pos',store,
   centralServiceIdentity:'fixture',serviceAudience:'fixture',rateLimit:async()=>{},
   verifyCentralCaller:async()=>({identity:'fixture',audience:'fixture'})});
 const request={method:'POST',action:'retire-access',headers:{'content-type':'application/json',authorization:'Bearer fixture'},
 body:{centralUid:uid,productUid:uid,operationId:'x'.repeat(43),priorEpoch:1,targetEpoch:2}};
 const first=await handler(request);assert.equal(first.status,200);
 assert.deepEqual(await handler(request),first);
 assert.equal((await db.doc(admission).get()).data().state,'revoking');
 await assert.rejects(bridge.sessionLease('fake'));
 assert.equal((await gate(planRequest)).planId,'free_offline');
 assert.deepEqual((await db.doc(business).get()).data(),{total:5,fixture:true});
 console.log('PASS: real emulator concurrent transactions, rollback, exchange replay denial, persisted membership removal, RSA signature, approval creation/audit and transactional operator revoke race/composition/denial and atomic issuance dedupe/renewal/rollback, entitlement revision/revocation and scoped plan, logout retry, mint-failure tombstone, retirement retry, free fallback, business preservation');
})().finally(async()=>{await db.terminate();}).catch(error=>{console.error(error);process.exitCode=1;});
