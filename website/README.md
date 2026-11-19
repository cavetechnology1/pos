# Cave POS static website

This directory contains the bilingual product landing, beta-access and support
pages, the existing legal pages, and the retained app update feed. It is separate
from Flutter's `web/` application template.

The landing describes the free offline workspace (owner plus one employee) and
optional Cloud services in preparation. It offers no new public installer or paid
activation. Dark screenshots are current source renders with fictional demo data. Light and
Black retain the earlier sample captures; no released native installer is implied.
Platform and hardware availability require their own checks.

## Local verification

From the repository root, with Node 22+ and Chrome installed:

```sh
node --check website/assets/app.js
node tool/check-pos-website.cjs /private/tmp/cave-pos-website-preview
```

Use a fresh output directory. `CHROME_BIN` can select another compatible browser.
The checker serves clean URLs on loopback, creates its own temporary browser
profile, checks English/Arabic and LTR/RTL, light/dark/black themes, desktop/mobile
widths, local assets, navigation, gallery keyboard handling, theme persistence and
unavailable/corrupt/stalled update-feed responses. Screenshots stay outside Git.
No Firebase emulator or product credentials are required.

All fonts, product marks and app screenshots are local assets. Visitor language
and theme preferences are local; the site makes no product-service configuration
query. The only app-data fetch is the same-origin saved update feed.

## Retained compatibility files

`updates/latest.json` is consumed by existing app versions. Its bytes, version,
download URL and customer update behavior are deliberately unchanged by this
landing refresh. The website labels it earlier release information. That does
not verify whether historical installers are currently available.

The privacy and terms documents remain byte-identical to the previous source.
The footer keeps the product identity separate from Powered by Cave.

## Publication

These are locally reviewed source changes. No hosting deployment, new installer
publication, pricing or live payment activation is established by this folder.
Publishing requires the owner's separate approval of a concrete release proposal.
