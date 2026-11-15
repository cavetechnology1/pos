'use strict';
const { PROJECT_ID } = require('./pos-native-handler.cjs');
const WRITE = new Set(['posSaasApprovals','posSaasApprovalAudit']);
const READ = new Set([...WRITE,'posSaasApprovers','posSaasOperators','posOrganizations','posBranches','posRegisters','posInstallations']);
const deny = () => { throw Error('pos_approval_store_unavailable'); };
/** Inject a trusted Admin Firestore instance. No SDK initialization, credentials,
 * provisioning, listener or environment auto-enable. Approval and audit creation only; authority records read-only, no business paths.
 */
function createPosFirestoreApprovalStore({enabled=false,firestore}={}) {
  function pathRef(path,writing=false) {
    if(typeof path!=='string')deny();
    const parts=path.split('/');
    if(parts.length!==2 || !(writing?WRITE:READ).has(parts[0]) ||
       !/^[A-Za-z0-9:_-]{1,128}$/.test(parts[1]))deny();
    return firestore.doc(path);
  }
  return Object.freeze({projectId:PROJECT_ID,atomic:async callback=>{
    if(!enabled || !firestore || firestore.projectId!==PROJECT_ID ||
       typeof firestore.runTransaction!=='function' || typeof firestore.doc!=='function' ||
       typeof callback!=='function')deny();
    return firestore.runTransaction(async transaction=>{
      let writing=false,active=true;
      try{return await callback(Object.freeze({
        get:async path=>{
          if(!active||writing)deny();
          const snapshot=await transaction.get(pathRef(path));
          return snapshot.exists?snapshot.data():undefined;
        },
        create:(path,value)=>{
          if(!active || !value || typeof value!=='object' || Array.isArray(value))deny();
          const ref=pathRef(path,true);writing=true;
          transaction.create(ref,value);
        },
      }));}finally{active=false;}
    });
  }});
}
module.exports={createPosFirestoreApprovalStore};
