'use strict';
const {test}=require('node:test');const assert=require('node:assert/strict');
const {createPosIssuanceApprover}=require('../pos-issuance-approver.cjs');
function fixture(){
 const base={projectId:'cave-pos',state:'active',revokedAt:null};
 const operator={...base,uid:'admin',actions:['issue','renew'],organizationIds:['org']};
 const approval={...base,operationId:'operation',operatorUid:'admin',action:'issue',organizationId:'org',branchId:'branch',registerId:'register',planId:'fixture',validFrom:1,expiresAt:1000,approvalExpiresAt:200};
 const rows=new Map([['posSaasOperators/admin',operator],['posSaasApprovals/operation',approval],['localStaff/owner',{role:'owner'}]]);
 let reads=0,verifications=0,time=100;
 const options={enabled:true,projectId:'cave-pos',store:{projectId:'cave-pos',readSnapshot:async fn=>fn({get:async p=>{reads++;return structuredClone(rows.get(p));}})},
 verifyOperator:async assertion=>{verifications++;assert.equal(assertion,'synthetic');return {projectId:'cave-pos',uid:'admin',expiresAt:300};},now:()=>time};
 return {rows,operator,approval,options,reads:()=>reads,verifications:()=>verifications,setTime:x=>{time=x;}};
}
const command={operationId:'operation',assertion:'synthetic'};
test('backend approval only, no caller-supplied authority scope plan or window',async()=>{
 const f=fixture(),before=structuredClone(f.rows);
 const result=await createPosIssuanceApprover(f.options)({...command,operatorUid:'owner',organizationId:'other',planId:'evil',expiresAt:99999,role:'owner'});
 assert.deepEqual(result,{projectId:'cave-pos',operationId:'operation',organizationId:'org',branchId:'branch',registerId:'register',planId:'fixture',validFrom:1,expiresAt:1000});
 assert.equal(Object.isFrozen(result),true);assert.deepEqual(f.rows,before);assert.equal(f.reads(),2);
});
test('disabled malformed and wrong project deny before identity or store access',async()=>{
 const f=fixture();for(const patch of [{enabled:false},{projectId:'other'},{store:{...f.options.store,projectId:'other'}}])await assert.rejects(createPosIssuanceApprover({...f.options,...patch})(command));
 for(const patch of [{operationId:'../x'},{assertion:''},{operationId:null}])await assert.rejects(createPosIssuanceApprover(f.options)({...command,...patch}));
 assert.equal(f.reads(),0);assert.equal(f.verifications(),0);
});
test('fresh identity required and failure cannot fall back to caller/local role',async()=>{
 const f=fixture();for(const identity of [null,{projectId:'other',uid:'admin',expiresAt:300},{projectId:'cave-pos',uid:'../bad',expiresAt:300},{projectId:'cave-pos',uid:'admin',expiresAt:100}])
 await assert.rejects(createPosIssuanceApprover({...f.options,verifyOperator:async()=>identity})(command));
 await assert.rejects(createPosIssuanceApprover({...f.options,verifyOperator:async()=>{throw Error('unavailable');}})(command));
});
test('missing revoked wrong operator action or organization denies, no broad roles',async()=>{
 for(const [key,patch] of [
 ['posSaasOperators/admin',{uid:'other'}],['posSaasOperators/admin',{state:'revoked'}],['posSaasOperators/admin',{revokedAt:1}],
 ['posSaasOperators/admin',{actions:[],role:'owner'}],['posSaasOperators/admin',{organizationIds:['*']}],
 ['posSaasApprovals/operation',{operatorUid:'other'}],['posSaasApprovals/operation',{operationId:'other'}],
 ['posSaasApprovals/operation',{action:'delete'}],['posSaasApprovals/operation',{organizationId:'other'}],
 ['posSaasApprovals/operation',{revokedAt:1}],['posSaasApprovals/operation',{projectId:'other'}],
 ['posSaasApprovals/operation',{approvalExpiresAt:100}],['posSaasApprovals/operation',{expiresAt:100}],
 ['posSaasApprovals/operation',{validFrom:-1}],['posSaasApprovals/operation',{addons:[]}],
 ]){const f=fixture();Object.assign(f.rows.get(key),patch);await assert.rejects(createPosIssuanceApprover(f.options)(command),key+JSON.stringify(patch));}
 for(const key of ['posSaasOperators/admin','posSaasApprovals/operation']){const f=fixture();f.rows.delete(key);await assert.rejects(createPosIssuanceApprover(f.options)(command));}
});
test('clock and permission rechecked every call; store outage denies',async()=>{
 const f=fixture(),approve=createPosIssuanceApprover(f.options);await approve(command);f.operator.actions=[];await assert.rejects(approve(command));assert.equal(f.verifications(),2);
 f.operator.actions=['issue'];for(const time of [200,NaN,Infinity,-1]){f.setTime(time);await assert.rejects(approve(command));}
 await assert.rejects(createPosIssuanceApprover({...f.options,store:{projectId:'cave-pos',readSnapshot:async()=>{throw Error('offline');}}})(command));
});
