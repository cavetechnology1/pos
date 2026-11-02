# Native Cave Shops merchant agreement — staged review only

Status: NOT DEPLOYED. `nativeShopLegalAcceptanceEnabled=false`. No published legal release exists and no draft IDs are accepted. This source must not be included in the operational currency/branding release. Existing installed clients and production rules are unchanged.

## Contract and scope

The shared `shop-lifecycle-v1` / `shops-merchant-legal-v1` client uses authenticated `shopLifecycle` preflight and mutation only. No direct client shop-create fallback remains. The canonical proposal is `cave-shared-legal-v1`, application `shops`, links `https://cave.technology/terms#shops`, `/privacy-policy#shops`, `/license#shops`, with `?lang=en|ar`. The Landing draft candidate is not an effective release. Final approved immutable bundle/document IDs, three document hashes and archived URLs must match the server policy. Terms/License agreement and Privacy acknowledgment are separate unchecked controls; neither marketing consent nor a waiver of mandatory rights is inferred.

Consent is separate from the public shop record. The server, not the device, determines actor/action/time and stores the private acceptance receipt atomically. Existing users/shops receive no retroactive acceptance. Native UI checks are not a substitute for production server/rules enforcement.

The actor-bound durable request journal is written before sending. Retry queries original status and preserves the original version and payload. Cancel requests an idempotent tombstone; a committed reply recovers the same shop rather than deleting it. Version/actor/locale changes clear consent. Lost replies, offline errors, double clicks, storage failures and changed actors do not silently create a second shop or invent acceptance. Recovery may remain blocked pending reviewed backend/legal rollout.

## Checked coverage

- Shared contract unit cases: 20 per client, including stale/draft/missing policy, altered receipt, actor changes, durable pending intent, retry/cancel races and disabled-rollout recovery.
- Shared EN/AR agreement widget cases: 5 per client, official links, unchecked controls, resets, disabled publication.
- Actual Node backend guard checks of Dart-generated EN/AR envelopes from both clients:4 accepted synthetic final-policy cases; 20 tampered envelopes rejected; 4 disabled-policy cases rejected. No callable or production write.
- Framework analyze: no issues. Full test runs use cached dependencies (`flutter test --no-pub --concurrency=2`).

## Activation gates and limits

1. Approve factual/legal content and publish immutable canonical EN/AR documents and manifest. Legal drafts are not published.
2. Deploy reviewed compatible lifecycle receipt validation before enabling native acceptance; close direct-write bypasses only in a coordinated approved rollout. Do not infer assent from older clients. Preserve authenticated owner/tenant admission and least privilege.
3. Revalidate fresh policy pins, native runtime support and signed release binaries. This work uses local fixtures/widget tests; installed binaries, real sign-in and production mutation are not exercised.
4. Do not deploy or push this branch under the current operational release approval. Local source review is not policy publication or IAM approval.

## Account creation is a distinct dependency

The native **mobile** main still has email/password registration (`AuthRemoteDataSourceImpl.signUp` -> `FirebaseAuth.createUserWithEmailAndPassword`) and Google `signInWithCredential`, which can provision a new Firebase identity. These authentication paths are unchanged by this merchant agreement. There is no existing native Cave Accounts SSO client in mobile main. Thus account-level agreement coverage is NOT complete for mobile. A checkbox in shop creation cannot resolve this, and diverting signup to Accounts without a compatible native broker could strand users. Activation requires a separately reviewed central-registration/native-return contract (including Google first-use) coordinated with the Accounts owner; do not silently disable existing sign-in or pretend an after-the-fact receipt precedes identity creation.

POS browser registration already hands off to Shops `/register` with the existing secure device-link `returnTo`; browser/native central-session linking remains unchanged. Account-level consent must be enforced at that web/Accounts entry point. Offline POS business profile creation is not creation of a hosted Cave Shops tenant or grant of a POS software licence. The shared Shops schedule does not silently bind unrelated apps.

## POS evidence

Base main: `c10eee3ab7dbcd6cdf691e055602c2b3894fd640`. Full suite: 1122 passed plus one pre-existing skip; new cases 36. Actual dialog cases 4 in EN/AR cover cancel, required choices and duplicate confirm. SQLite/service cases 7 cover tenant isolation, profile-push false/throw, lost response, link failure, actor switch and same-shop recovery. Profile push/link must complete before acknowledging the original server receipt. If partly linked, recovery is status-only; it cannot resubmit create under a different tenant. Existing device/central browser sign-in was not modified.
