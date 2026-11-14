'use strict';
// Cross-language fixture only: no socket, SDK, credentials or environment config.
const {createPosPlanOverviewHandler}=require('../../pos-plan-overview-handler.cjs');
const mode=process.argv[2];
if(!['active','free','revoked'].includes(mode))throw Error('invalid_fixture');
const handler=createPosPlanOverviewHandler({enabled:true,productOrigin:'https://pos.example.test',now:()=>100000,
 rateLimit:async()=>{},sessionLease:async()=>({projectId:'cave-pos',productUid:'user',expiresAt:200000}),
 authorizeInstallation:async()=>mode==='revoked'?null:{organizationId:'org',branchId:'branch',registerId:'register'},
 readOverview:async()=>({catalog:[{id:'synthetic',nameEn:'Synthetic only',nameAr:'اختبار فقط',descriptionEn:'Not a commercial plan',descriptionAr:'ليست خطة تجارية'}],
 activePlanId:mode==='active'?'synthetic':null,expiresAt:mode==='active'?190000:null})});
handler({method:'POST',headers:{'content-type':'application/json','x-cave-request':'1',authorization:'Bearer fixture-only'},body:{installationId:'install'},rateLimitKey:'fixture'})
 .then(result=>process.stdout.write(JSON.stringify(result))).catch(()=>{process.exitCode=1;});
