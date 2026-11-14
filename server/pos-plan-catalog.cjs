'use strict';
const {PROJECT_ID}=require('./pos-native-handler.cjs');
const ID=/^[A-Za-z0-9:_-]{1,128}$/;
/** Trusted operator configuration only, never an HTTP payload. No prices,
 * default paid plans or addon model. A private copy prevents caller mutation.
 * Returns a snapshot for the resolver; reconstruct when approved config changes.
 */
function createPosPlanCatalog({enabled=false,projectId,plans}={}) {
 if(!enabled)return new Map();
 if(projectId!==PROJECT_ID || !Array.isArray(plans) || plans.length>100)
  throw Error('invalid_pos_catalog');
 const result=new Map();
 for(const plan of plans){
  if(!plan || typeof plan!=='object' || Array.isArray(plan) ||
   Object.keys(plan).some(k=>!['planId','enabled','features'].includes(k)) ||
   typeof plan.planId!=='string' || !ID.test(plan.planId) || plan.planId==='free_offline' || result.has(plan.planId) ||
   typeof plan.enabled!=='boolean' || !Array.isArray(plan.features) || plan.features.length>100 ||
   !plan.features.every(f=>typeof f==='string'&&/^[A-Z0-9_]{1,64}$/.test(f)))throw Error('invalid_pos_catalog');
  result.set(plan.planId,Object.freeze({enabled:plan.enabled,features:Object.freeze([...new Set(plan.features)])}));
 }
 return result;
}
module.exports={createPosPlanCatalog};
