'use strict';
const { PROJECT_ID } = require('./pos-native-handler.cjs');
const READ = new Set(['caveAuthPolicy','accountAdmission','caveSessions','deletionAccessReceipts']);
const WRITE = new Set(['accountAdmission','caveSessions','deletionAccessReceipts']);
const deny = () => { throw Error('pos_store_unavailable'); };
/** Inject a trusted Admin Firestore instance. No SDK initialization, credentials,
 * provisioning, listener or environment auto-enable. Never accepts business paths.
 */
function createPosFirestoreStore({enabled=false,firestore}={}) {
  function pathRef(path,writing=false) {
    if(typeof path!=='string')deny();
    const parts=path.split('/');
    if(parts.length!==2 || !(writing?WRITE:READ).has(parts[0]) ||
       !/^[A-Za-z0-9:_-]{1,128}$/.test(parts[1]) ||
       (parts[0]==='caveAuthPolicy' && parts[1]!=='rollout'))deny();
    return firestore.doc(path);
  }
  return Object.freeze({atomic:async callback=>{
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
        set:(path,value)=>{
          if(!active || !value || typeof value!=='object' || Array.isArray(value))deny();
          const ref=pathRef(path,true);writing=true;
          transaction.set(ref,value);
        },
      }));}finally{active=false;}
    });
  }});
}
module.exports={createPosFirestoreStore};
