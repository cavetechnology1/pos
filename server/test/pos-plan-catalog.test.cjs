'use strict';
const {test}=require('node:test');const assert=require('node:assert/strict');
const {createPosPlanCatalog}=require('../pos-plan-catalog.cjs');
const valid=()=>({enabled:true,projectId:'cave-pos',plans:[{planId:'fixture-only',enabled:true,features:['FIXTURE_ONLY']}]});
test('catalog is empty by default and uses copied trusted configuration',()=>{
 assert.equal(createPosPlanCatalog().size,0);const config=valid(),catalog=createPosPlanCatalog(config);
 config.plans[0].features.push('OTHER');assert.deepEqual(catalog.get('fixture-only').features,['FIXTURE_ONLY']);
 assert.throws(()=>catalog.get('fixture-only').features.push('OTHER'));assert.equal(catalog.has('free_offline'),false);
});
test('catalog rejects foreign product, addon/pricing config and malformed or duplicate plans',()=>{
 for(const mutate of [x=>x.projectId='cave-restaurants',x=>delete x.plans[0].planId,x=>x.plans[0].planId=null,x=>x.plans[0].planId=123,x=>x.plans[0].price=5,x=>x.plans[0].addons=[],x=>x.plans[0].planId='free_offline',x=>x.plans.push(x.plans[0]),x=>x.plans[0].features=['bad feature'],x=>x.plans[0].enabled='true']){
  const cfg=valid();mutate(cfg);assert.throws(()=>createPosPlanCatalog(cfg));
 }
});
test('disabled plans stay disabled and feature duplication cannot expand grant',()=>{
 const cfg=valid();cfg.plans[0].enabled=false;cfg.plans[0].features.push('FIXTURE_ONLY');
 assert.deepEqual(createPosPlanCatalog(cfg).get('fixture-only'),{enabled:false,features:['FIXTURE_ONLY']});
});
