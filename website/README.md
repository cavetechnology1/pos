# pos.cave.technology website

This directory is a standalone static website package for:

- Product landing page
- Download links
- Support page
- Privacy + Terms pages
- In-app update feed endpoint used by desktop app (`updates/latest.json`)

## Folder structure

- `index.html` — landing
- `downloads.html` — platform download links
- `support.html` — support and troubleshooting entry
- `privacy.html` — privacy policy
- `terms.html` — terms of service
- `updates/latest.json` — update checker manifest (consumed by app)
- `assets/styles.css` + `assets/app.js` — shared static assets
- `assets/screenshots/` — actual English/Arabic desktop screens with sample data
- `robots.txt`, `sitemap.xml`, `_headers`, `CNAME` — hosting/runtime metadata

## Local preview

Preview with Firebase Hosting so extensionless page links and redirects behave
the same way as the published site. Run from the repository root:

```bash
firebase emulators:start --only hosting --project demo-cave-pos-preview
```

Open the localhost URL printed by the emulator. Python's plain `http.server`
does not resolve the website's `/downloads` and `/support` clean URLs.

The homepage includes a keyboard-accessible screenshot gallery. Language switches
both the copy and the screenshots; Arabic branding reads «كهف نقطة مبيع».
The navbar uses sun/moon icons with localized accessible labels and tooltips.

Regenerate the six screenshots using an isolated sample database:

```powershell
$env:SCREENS_OUT = "$PWD/website/assets/screenshots"
flutter test tool_screens/main_screens_test.dart --name '^(pos|products|dashboard) (en|ar)$'
```

Run `node tool/check-pos-website.cjs .dart_tool/website-preview` with Node 22+
and Chrome installed (`CHROME_BIN` can point to Edge). This checks languages,
themes, responsive layouts, image loading, dialog keyboard dismissal and persistence.

## Current hosting and rollout

Firebase Hosting serves `website/` through the existing `cave-pos` site and
project configured in `firebase.json` and `.firebaserc`. Deploy from the repository
root with `firebase deploy --only hosting`. The deferred Cloudflare configuration
also serves `website/` with extensionless URLs. The Flutter `web/` directory is
an app build template and must not be used as this website's asset directory.

The landing and support pages explain the next desktop release’s Guest,
Registered Free, Starter and Growth capacities, optional local sign-in, verified
backup/restore, premium previews and owner-run archival. Registered local
products and customers are unlimited; Registered Free includes three local employees
plus the owner, and usable paid plans can increase that allowance. Cloud catalog, orders,
media and staff seats have independently configured allowances. Starter/Growth
are capacity examples, not promises that existing plans have changed. Both team
allowances default to three for new contracts; admins can configure larger paid
teams. Owner plan comparisons show actual numeric limits from Cave Shops. These messages apply to the next desktop
release, as the visible rollout note states. Existing subscription prices and
allowances remain unchanged until an administrator explicitly updates a plan.

Deploy the shared Cave Shops registration, capacity, media and archive functions,
Firestore indexes and rules **before** publishing web/mobile/desktop clients that
call them. Test and publish the new desktop installers before changing the update
feed. The existing `updates/latest.json` and download URLs are intentionally kept.

## Browser verification

With Node 22+ and Chrome installed, run from the repository root:

```bash
node tool/check-pos-website.cjs /tmp/cave-pos-website-preview
```

Set `CHROME_BIN` if Chrome is installed elsewhere. The checker serves the static
site on localhost using Firebase-style clean URLs and uses an isolated temporary
browser profile. It checks all pages, English/Arabic, LTR/RTL, light/dark themes,
phone/desktop widths, page assets, HTTP/console errors, navigation, persisted
preferences and blocked localStorage. To check actual hosting redirects, set
`POS_WEBSITE_ORIGIN` to a running local hosting emulator's origin.
Screenshots are written outside the repository; the browser profile is removed.

## Update manifest schema

The app reads: `https://pos.cave.technology/updates/latest.json`

Required keys:

- `version` (string) — latest app version
- `download_url` (string) — URL opened by app for update

Optional keys:

- `notes` (string) — release notes shown in app dialog
- `min_supported_version` (string) — forces update if app version is lower

Example:

```json
{
  "version": "1.0.1",
  "download_url": "https://github.com/Shmaisanymostafa/pos_desktop/releases/tag/v1.0.1",
  "notes": "Minor fixes and performance improvements.",
  "min_supported_version": "1.0.0"
}
```

## Release process (recommended)

1. Build desktop artifacts for macOS/Windows/Linux.
2. Publish release assets on GitHub Releases.
3. Update `website/updates/latest.json` with new values.
4. Deploy website folder.
5. Verify in app: **Settings → Others → Check for Updates**.

## Important operational notes

- Keep `updates/latest.json` uncached (`Cache-Control: no-store` in `_headers`).
- Use one stable `download_url` per release.
- If a release is mandatory, increase `min_supported_version`.
