# Native acceptance — 2026-11-18

## Baseline inspected artifact

Cave POS Beta 1.2.1 (5), source `1977a15b698537e3ec366045218e3759c4af83d0`,
bundle identity `technology.cave.pos.beta`. Before launch, the complete bundle
manifest matched its prior independent inspection exactly: `9f78e50f721784e758d30e172debf9532d0067f0d718e724f308bfb14fd2b77f`.
This is the existing isolated normal-entrypoint beta, ad-hoc signed and without
Accounts, Cloud, legacy Shops, restaurant or QA activation. It is not a newly
built commercial client, Developer ID signature, notarization or release.

Native controls are available again. An initial launch call stalled, then the
actual first-use form was observed. No OS security protection was bypassed.

## Observed with disposable fictional beta data

- Open-shop local setup completed without an online account or password.
- Product creation from the dashboard saved exact values (cost 2.00, sale 4.50,
  stock 10) in the isolated beta SQLite database. The product form correctly
  rejected an absent SKU before the final successful save.
- **Release blocker found:** dashboard and checkout retained the previous empty
  product-provider result after that route returned. Direct SKU lookup also read
  the stale cached list. The saved row remained present; no duplicate product was
  created to work around the problem. A central refresh fix and exact UI-route
  regression are in progress.
- **Onboarding follow-up:** the standalone dashboard still shows an optional
  legacy online-shop connection step even though that lane is off. Remove the
  dead action under the standalone policy before acceptance.

Only the beta-private marker and whitelisted fictional product fields were read
for diagnosis. No production database, credentials, recovery keys or signing
material were copied into this record. No physical printer, real payment, live
identity or customer data was used.

Native sale/receipt/return, restart, upgrade and backup/restore acceptance remain
unfinished. Source-level combined workflow, process recovery and commercial
pairing tests are separate evidence; see [source qualification](commercial-integration-qualification.md).
After the fixes, build a clean candidate and bind acceptance to its exact bytes.
No archive, prerelease publication, deployment or release approval is established.
