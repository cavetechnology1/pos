'use strict';
const {PROJECT_ID}=require('./pos-native-handler.cjs');
const id=x=>typeof x==='string'&&/^[A-Za-z0-9:_-]{1,128}$/.test(x);
/** Dormant, read-only HTTP boundary. Trusted composition must supply fresh
 * Accounts lease, membership authorizer and server-owned overview reader.
 * This display DTO never grants features. No listener, billing or mutations.
 */
function createPosPlanOverviewHandler({enabled=false,productOrigin,sessionLease,
 authorizeInstallation,readOverview,rateLimit,now=()=>Date.now(),requestTimeoutMs=15000}={}) {
 let originOK=false;
 try {const u=new URL(productOrigin);originOK=u.protocol==='https:'&&u.origin===productOrigin&&
 !u.hostname.endsWith('.')&&!u.username&&!u.password&&
 !/(^|\.)shops\.cave\.technology$/.test(u.hostname)&&
 !['cave-shops.web.app','cave-shops.firebaseapp.com'].includes(u.hostname);}catch(_){}
 const response=(status,body)=>({status,headers:{'Content-Type':'application/json; charset=utf-8','Cache-Control':'no-store',
 'X-Content-Type-Options':'nosniff','Referrer-Policy':'no-referrer'},body});
 return async request=>{
  const fail=(status,code)=>response(status,{error:{code}});
  if(!enabled||!originOK||!Number.isInteger(requestTimeoutMs)||requestTimeoutMs<1||requestTimeoutMs>15000||![sessionLease,authorizeInstallation,readOverview,rateLimit,now].every(x=>typeof x==='function'))return fail(503,'pos_online_not_available');
  let timer;
  try {
   const start=now();
   if(!Number.isSafeInteger(start)||start<0)throw Error();
   const deadline=new Promise((_,reject)=>{timer=setTimeout(()=>reject(Error('deadline')),requestTimeoutMs);});
   const bounded=operation=>Promise.race([Promise.resolve().then(operation),deadline]);
   const h=request?.headers||{},b=request?.body;
   if(request?.method!=='POST'||h['x-cave-request']!=='1'||
    !/^application\/json(?:;|$)/i.test(h['content-type']||'')||
    !b||Array.isArray(b)||Object.keys(b).join(',')!=='installationId'||!id(b.installationId))return fail(400,'invalid_request');
   if(h.origin&&h.origin!==productOrigin)return fail(403,'origin_not_allowed');
   if(!/^Bearer [^\s]{1,8192}$/.test(h.authorization||''))return fail(401,'sign_in_required');
   const installationId=b.installationId,bearer=h.authorization.slice(7),rateLimitKey=request.rateLimitKey;
   await bounded(()=>rateLimit(rateLimitKey));
   const lease=await bounded(()=>sessionLease(bearer));
   if(lease?.projectId!==PROJECT_ID||!id(lease.productUid)||!Number.isSafeInteger(start)||start<0||
    !Number.isSafeInteger(lease.expiresAt)||lease.expiresAt<=start||lease.expiresAt>start+3660000)return fail(401,'sign_in_required');
   const uid=lease.productUid,leaseEnd=lease.expiresAt;
   const scope=await bounded(()=>authorizeInstallation({productUid:uid,installationId}));
   if(!scope||!['organizationId','branchId','registerId'].every(k=>id(scope[k])))return fail(403,'installation_not_available');
   const fixedScope=Object.freeze(Object.fromEntries(['organizationId','branchId','registerId'].map(k=>[k,scope[k]])));
   // Reader must freshly resolve current entitlement, revocation and configured
   // display catalog for this authorized scope; client cannot supply plan fields.
   const value=await bounded(()=>readOverview({productUid:uid,installationId,scope:fixedScope}));
   // Revalidate after the potentially slow reader. This narrows races but is not
   // a cross-service atomic snapshot; the DTO remains display-only.
   const finalLease=await bounded(()=>sessionLease(bearer));
   if(finalLease?.projectId!==PROJECT_ID||finalLease.productUid!==uid||
    !Number.isSafeInteger(finalLease.expiresAt))return fail(401,'sign_in_required');
   const finalScope=await bounded(()=>authorizeInstallation({productUid:uid,installationId}));
   if(!finalScope||!Object.keys(fixedScope).every(k=>finalScope[k]===fixedScope[k]))return fail(403,'installation_not_available');
   const checkedAt=now();
   if(!Number.isSafeInteger(checkedAt)||checkedAt<start||checkedAt>=leaseEnd||checkedAt>=finalLease.expiresAt||checkedAt>=start+60000)return fail(401,'sign_in_required');
   if(!value||!Array.isArray(value.catalog)||value.catalog.length>100)throw Error();
   const ids=new Set();
   const catalog=value.catalog.map(p=>{
    if(!p||!id(p.id)||p.id==='free_offline'||ids.has(p.id))throw Error();ids.add(p.id);
    const out={id:p.id};
    for(const k of ['nameEn','nameAr','descriptionEn','descriptionAr']){
     if(typeof p[k]!=='string'||!p[k].trim()||p[k].length>(k.startsWith('name')?128:2000))throw Error();out[k]=p[k];
    }return out;
   });
   const activePlanId=value.activePlanId??null,expiresAt=value.expiresAt??null;
   if((activePlanId===null)!==(expiresAt===null)||
    (activePlanId!==null&&(!ids.has(activePlanId)||!Number.isSafeInteger(expiresAt)||expiresAt<=checkedAt)))throw Error();
   return response(200,{projectId:PROJECT_ID,installationId,productUid:uid,checkedAt,
    validUntil:Math.min(start+60000,leaseEnd,finalLease.expiresAt,expiresAt??Infinity),catalog,activePlanId,expiresAt});
  }catch(_){return fail(503,'pos_online_not_available');}finally{clearTimeout(timer);}
 };
}
module.exports={createPosPlanOverviewHandler};
