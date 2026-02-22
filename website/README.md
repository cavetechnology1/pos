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
- `robots.txt`, `sitemap.xml`, `_headers`, `CNAME` — hosting/runtime metadata

## Local preview

Run any static server from the `website/` directory.

Example (Python):

```bash
cd website
python3 -m http.server 8080
```

Open: `http://localhost:8080`

## Production deployment options

### Option A: Cloudflare Pages

1. Create a new Pages project linked to this repository.
2. Configure **build command** as empty.
3. Configure **output directory** as `website`.
4. Add custom domain: `pos.cave.technology`.
5. Ensure DNS `CNAME` points to your Pages hostname.

### Option B: Netlify

1. New site from Git.
2. Build command: empty.
3. Publish directory: `website`.
4. Configure custom domain `pos.cave.technology`.

### Option C: GitHub Pages

1. Publish from branch/folder containing `website` content.
2. Configure `pos.cave.technology` domain.
3. Verify `CNAME` file is included.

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
