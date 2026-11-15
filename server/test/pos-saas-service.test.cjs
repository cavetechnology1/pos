'use strict';
const {test}=require('node:test');const assert=require('node:assert/strict');
const {createPosSaasService}=require('../pos-saas-service.cjs');
test('service disabled or foreign project cannot issue and stays free offline',async()=>{
 for(const config of [{},{enabled:true,projectId:'cave-restaurants'}]){
 const service=createPosSaasService(config);await assert.rejects(service.issue({}));
 assert.equal((await service.resolve({bearer:'untrusted',installationId:'i',signedEntitlement:'fake'})).planId,'free_offline');
 }
});
test('missing trusted production ports fail closed even with approved fixture catalog',async()=>{
 const service=createPosSaasService({enabled:true,projectId:'cave-pos',plans:[{planId:'fixture',enabled:true,features:[]}]});
 await assert.rejects(service.issue({operationId:'op',assertion:'fake'}));assert.equal((await service.resolve({})).onlinePlan,false);
});
