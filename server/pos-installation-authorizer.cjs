'use strict';
const { PROJECT_ID } = require('./pos-native-handler.cjs');
const validId = value => typeof value === 'string' && /^[A-Za-z0-9:_-]{1,128}$/.test(value);
const active = row => row && row.projectId === PROJECT_ID &&
  row.state === 'active' && row.revokedAt === null;

/** Read-only, server-owned authorization for the online plan gate.
 * Call only after sessionLease admission. productUid is that admitted identity,
 * not a request body identity; installationId is merely an untrusted selector.
 * The trusted store must provide a coherent readSnapshot callback exposing get.
 * All five records are server-managed; no local staff/profile/role is consulted.
 * No wildcard or owner-role privilege is inferred. Membership must explicitly
 * allow this register. This is plan scope authorization, not device attestation
 * or authorization to mutate business data. Disabled by default, no caching.
 */
function createPosInstallationAuthorizer({ enabled = false, projectId, store } = {}) {
  return async ({ productUid, installationId } = {}) => {
    if (!enabled || projectId !== PROJECT_ID || store?.projectId !== PROJECT_ID ||
        typeof store.readSnapshot !== 'function' || !validId(productUid) || !validId(installationId)) return null;
    try {
      return await store.readSnapshot(async reader => {
        if (typeof reader?.get !== 'function') return null;
        const installation = await reader.get(`posInstallations/${installationId}`);
        if (!active(installation) || installation.installationId !== installationId ||
            !['organizationId', 'branchId', 'registerId'].every(k => validId(installation[k]))) return null;
        const { organizationId, branchId, registerId } = installation;
        const organization = await reader.get(`posOrganizations/${organizationId}`);
        const branch = await reader.get(`posBranches/${branchId}`);
        const register = await reader.get(`posRegisters/${registerId}`);
        const membership = await reader.get(`posMemberships/${organizationId}/users/${productUid}`);
        if (![organization, branch, register, membership].every(active) ||
            organization.organizationId !== organizationId ||
            branch.branchId !== branchId || branch.organizationId !== organizationId ||
            register.registerId !== registerId || register.organizationId !== organizationId ||
            register.branchId !== branchId || register.installationId !== installationId ||
            membership.productUid !== productUid || membership.organizationId !== organizationId ||
            !Array.isArray(membership.allowedRegisterIds) ||
            !membership.allowedRegisterIds.every(validId) ||
            !membership.allowedRegisterIds.includes(registerId)) return null;
        return Object.freeze({ organizationId, branchId, registerId });
      });
    } catch (_) { return null; }
  };
}
module.exports = { createPosInstallationAuthorizer };
