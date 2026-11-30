# Cave POS backend

Firebase project **`cave-pos`**, separate from Cave Shops. It does three things
for the desktop till:

1. **Sign in with Cave Accounts.** The till opens the Accounts page in the
   browser (PKCE, loopback callback), then this backend redeems the code and
   returns a Firebase sign-in token for the person's POS account. Accounts
   creates that account on the first sign-in (`provision`).
2. **Stores.** The owner creates a store; it is registered in Cave Cloud as a
   business (`productRef` = store ID, owner = the Cave account).
3. **Plans and billing through Cave Cloud.** Plans, quotes, Whish/cash
   checkout, receipts and the **signed plan record** all come from Cloud. The
   till stores the record and unlocks paid tools from it, offline for up to
   14 days between check-ins.

Selling, stock, receipts and backups never need this backend: the till works
fully offline without an account.

| Piece | File |
| --- | --- |
| Routes (`api` function) | `src/http.js` |
| Cave Accounts sign-in, sessions, provision/status/revoke | `src/accounts/` |
| Stores, plan check-in, billing (calls Cloud) | `src/stores.js`, `src/cloud/` |
| Firestore access (server-only, `firestore.rules` deny clients) | `src/store.js` |
| Function wiring, daily job, plan receiver | `index.js` |

`npm test` runs the backend tests with fake Accounts, Auth and Cloud.

## Turning it on (owner approval needed for each step)

1. **Project:** in `cave-pos` enable Firestore (native), Authentication with
   **every sign-in provider off**, and create the runtime service account
   `cave-pos-runtime@cave-pos.iam.gserviceaccount.com` (roles: Firestore user,
   Firebase Auth admin, log writer, and Service Account Token Creator on
   itself).
2. **Config:** `functions/.env.cave-pos` (not committed):
   ```
   CAVE_POS_CONFIG={"accountsOrigin":"https://accounts.cave.technology","clientId":"cave-pos-independent-desktop","accountsServiceIdentity":"<Accounts runtime SA>","accountsAudience":"https://accounts.cave.technology/api","serviceAudience":"https://pos.cave.technology/api","cloudUrl":"<cloudCore function URL>","cloudCallers":["cave-cloud-runtime@cave-cloud-34d0f.iam.gserviceaccount.com"],"receiverAudience":"https://us-central1-cave-pos.cloudfunctions.net/cloudEntitlements"}
   ```
3. **Deploy:** `firebase deploy --only functions,firestore:rules,hosting --project cave-pos`.
4. **Cave Accounts:** `node scripts/register-product.mjs --product=pos-independent --apply`
   (in the accounts repo), then set `enabled: true` on both documents.
5. **Cave Cloud:** seed the POS plans
   (`scripts/core-seed.mjs --admin <subject> --product pos --apply`), turn on
   plan-record signing and copy the public key into the app
   (`registry/entitlement-keys.json` → `assets/cave-registry/` here), then
   deploy Cloud so its registry lists the POS caller and receiver.
6. **App:** build with `--dart-define=CAVE_POS_ONLINE=true` (see the app's
   `lib/core/cloud/`), and the Firebase web API key of `cave-pos`.
