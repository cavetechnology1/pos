# Cave POS static website

This directory contains the bilingual product landing, beta-access and support
pages, the existing legal pages, and the retained app update feed. It is separate
from Flutter's `web/` application template.

The landing describes the free offline workspace (owner plus one employee) and
optional Cloud services in preparation. It offers no new public installer or paid
activation. All Light, Dark and Black screenshots are current source renders with fictional
demo data; no released native installer is implied.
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


## Layered device scenes — 2026-11-19

The existing three 1672×941 owner-view photographs are unchanged. The hero now
places the current 1440×900 POS screenshot above each photograph as a separate
DOM image, with a projective CSS transform calibrated to the inner display. A
second, tightly clipped copy of the original photograph restores the fingertip
in front of the display. The rounded display mask has the active theme's page
color underneath it while the screenshot loads. No generated or repainted UI is
used, and no new photo generation is claimed. The existing scene prompts and
original image provenance remain in `docs/design/landing-real-screen-hero.md`.

`HERO_SCENES` in `assets/app.js` records per-theme display corners and hand masks
in original-photo pixels. A ResizeObserver applies the original cover scale and
crop: desktop center / 48%, mobile 78% / 28% inside the retained 290px scene.
Mechanical photo coordinates stay left-to-right in Arabic; the real native
Arabic screenshot supplies the right-to-left interface. The shared copy-contrast
gradient remains above all scene layers; the screenshot itself has no filter,
opacity adjustment, regenerated text or mirrored pixels.

All 24 English/Arabic × Light/Dark/Black × POS/products/dashboard/customer-display
captures were refreshed from source `7ae2bd1` with fictional records. The hero,
gallery and enlarged dialog use the same `screens-20261119` asset revision. The
checker verifies native image selection/loading, projected corners, cover crop
and visible mobile placement alongside the existing gallery and theme behavior.
