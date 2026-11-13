# Independent POS native transport (source only)

`pos-native-handler.cjs` is a disabled transport adapter, **not a deployed or
complete backend**. It has no HTTP listener, Admin SDK, credentials, database,
Firebase configuration, payment provider or environment auto-enable path.
Run synthetic tests with `node --test server/test/pos-native-handler.test.cjs`.

The paired Flutter `PosAccountsConfiguration` proposes a distinct client ID
`cave-pos-independent-desktop` and project `cave-pos`. Existing
`cave-pos-desktop` is registered against Shops; reusing its name without a
reviewed registration change would retain the wrong service/authorization.
Both client and transport remain unconnected to the production application.

## Contract provenance

Reviewed source references (read-only, not changed by this increment):
- Accounts `912a1ff`: `adapters/web/bridge.ts`, `http-gateway.ts`,
  `deletion-access.ts`. Native exchange uses code + PKCE + exact callback;
  bridge redeems server-to-server and checks grant project/admission epoch.
- Shops `0d504f0`: `functions/caveAccounts/nativeSession.js`, `gateway.js`,
  `admission.js`, `provision.js`. Its session endpoint supplies the admission
  receipt expected by the desktop client. This is source evidence, not proof
  that the same package is deployed.

## Required trusted composition, still missing

1. Register POS's fixed native client, exact loopback path, project and workload
   service identity/audience in Accounts. Qualify ownership of the POS HTTPS
   origin. Client URL checks are guards, not proof of ownership; never use a
   user-entered backend URL.
2. Compose the reviewed bridge **for cave-pos and the new client**, including
   current replay/deletion/revocation safeguards. Supply a wrapper with
   `projectId: cave-pos`, `clientId: cave-pos-independent-desktop`, and
   `nativeExchange`. Derive those binding fields from the actual trusted bridge
   configuration, never HTTP/user input. The transport rejects mismatches, but
   declarations alone do not prove token provenance. Do not inject a Shops bridge.
3. Supply a real per-request rate limiter, a verified POS admission session lease,
   a bounded JSON HTTP parser and trusted peer key. The adapter does not verify
   tokens itself. It denies missing dependencies and inconsistent lease projects.
4. Implement new-product idempotent provisioning and service-authenticated
   status/revoke/retire-access. Do not copy Shops provisioning wholesale: it
   writes shop-owner roles, limits, shops arrays and separate profile documents.
   POS local employees must remain local; Cave Accounts is canonical identity
   and profile. Closing Accounts must retire access without deleting POS sales,
   inventory, financial history or backups.
5. POS-owned organization/branch/register authorization and plans-only catalog /
   signed entitlements still need implementation; this transport grants no paid
   feature, role or membership. No pricing is assumed.
6. Qualify emulators, wrong-project/role/isolation/revocation/retired-user tests,
   service configuration and cost approvals before enabling or deployment.

The tests use injected fake bridge/lease implementations and fake credentials.
They verify transport constraints and client namespace/protocol behavior, not
central grant verification or live Firebase behavior. No real provider was called.
