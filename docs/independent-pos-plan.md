# Independent retail POS release boundary — 2026-11-13

User decision: POS has not been deployed. No customer migration or data transfer
is needed. Preserve existing test records and previous integration work, however.

Cave Accounts remains the identity source for optional online services. The
free local POS must start and sell without Accounts, Shops or Firebase.
The existing Firebase Hosting project is `cave-pos`; Safari verification showed
its Firestore database has not been created. Do not blindly replace the legacy
project ID: its functions, rules and subscription contracts do not exist there.

## This increment

Default retail build disables all legacy CloudSyncService REST dispatch and
token admission, saved Shops links, sync scheduler, remote help refresh, legacy
proxy selection and cloud license maintenance. Shops settings/account/billing
and connection controls are hidden; old deep links go to local owner settings.
Saved preferences and business records are not deleted. Protocol code remains
on the prior branch and can be exercised only by explicit test build define
`CAVE_POS_LEGACY_SHOPS_ENABLED=true`; never set it for retail release builds.

This does **not** implement independent sign-in or plans. The current account
and billing screens are legacy Shops screens, so remain hidden until replacement
services are qualified. No backend provision/deployment was performed.

## Remaining

- Separate POS SaaS contract: organization/register/branch identities, plans only
  (no add-ons), signed entitlements, renewals and a free offline baseline.
- Register POS as a distinct Accounts product; no duplicate profile system.
- Confirm database region/cost policy and provision only with proper authority.
- Extract restaurant product/UI while preserving shared tested foundations.
- Native and full regression tests, old beta checkout reconciliation, release.
- Shops integration deferred, not revived implicitly by POS authentication.
