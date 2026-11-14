'use strict';
const { PROJECT_ID } = require('./pos-native-handler.cjs');

const ID = /^[A-Za-z0-9:_-]{1,128}$/;
const deny = () => { throw Error('pos_operator_store_unavailable'); };
// Read-only server-owned operator approval snapshot. No SDK/credentials,
// provisioning, cache, business reads, mutation methods or environment enablement.
function createPosFirestoreOperatorStore({enabled=false,firestore}={}) {
 return Object.freeze({projectId:PROJECT_ID,readSnapshot:async callback=>{
  if(!enabled || firestore?.projectId!==PROJECT_ID ||
    typeof firestore.runTransaction!=='function' || typeof firestore.doc!=='function' ||
    typeof callback!=='function')deny();
  return firestore.runTransaction(async transaction=>{
   let active=true;
   try{return await callback(Object.freeze({get:async path=>{
    if(!active || typeof path!=='string')deny();
    const p=path.split('/');
    if(p.length!==2 || !['posSaasOperators','posSaasApprovals'].includes(p[0]) || !ID.test(p[1]))deny();
    const snapshot=await transaction.get(firestore.doc(path));
    return snapshot.exists?snapshot.data():undefined;
   }}));}finally{active=false;}
  },{readOnly:true});
 }});
}
module.exports={createPosFirestoreOperatorStore};
