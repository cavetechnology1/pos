'use strict';
const {PROJECT_ID}=require('./pos-native-handler.cjs');
const {createPosPlanCatalog}=require('./pos-plan-catalog.cjs');
const {createPosIssuanceApprover}=require('./pos-issuance-approver.cjs');
const {createPosEntitlementIssuer}=require('./pos-entitlement-issuer.cjs');
const {createPosCurrentEntitlementPredicate}=require('./pos-current-entitlement.cjs');
const {createPosEntitlementVerifier}=require('./pos-entitlement-signature.cjs');
const {createPosInstallationAuthorizer}=require('./pos-installation-authorizer.cjs');
const {createPosOnlinePlanGate}=require('./pos-online-plan-gate.cjs');
/** POS-only composition over portable ports; no SDK, endpoint, provider or keys.
 * All injected services/configuration are trusted backend-owned dependencies.
 * Operator/approval records are revalidated inside the issuance transaction.
 * Identity verification must remain fresh, trusted and safe to repeat on retry.
 */
function createPosSaasService({enabled=false,projectId,plans,operatorStore,issuanceStore,
 entitlementStore,membershipStore,verifyOperator,signClaim,publicKey,bridge,now=()=>Date.now()}={}){
 const on=enabled===true&&projectId===PROJECT_ID;
 const catalog=createPosPlanCatalog({enabled:on,projectId,plans});
 const approveCommand=createPosIssuanceApprover({enabled:on,projectId,store:operatorStore,verifyOperator,now});
 const issue=createPosEntitlementIssuer({enabled:on,projectId,store:issuanceStore,catalog,approveCommand,revalidateApproval:approveCommand.withinTransaction,signClaim,now});
 const verifyCurrentEntitlement=createPosCurrentEntitlementPredicate({enabled:on,projectId,store:entitlementStore,now});
 const resolve=createPosOnlinePlanGate({enabled:on,bridge,catalog,now,
  authorizeInstallation:createPosInstallationAuthorizer({enabled:on,projectId,store:membershipStore}),
  verifySignedEntitlement:createPosEntitlementVerifier({publicKey,verifyCurrentEntitlement})});
 return Object.freeze({issue,resolve});
}
module.exports={createPosSaasService};
