# Vercel Migration Audit — Whats Play Music Player

**Audit Date:** 2026-12-11  
**Mode:** Read-Only Audit (completed before creating or modifying any files)  
**Repository:** `nikhilxrstudio-ctrl/Whats_play`  
**Current Live URL (GitHub Pages):** `https://nikhilxrstudio-ctrl.github.io/Whats_play/`  
**Current Deployment Source:** Branch `main` → `/docs`

---

## 1. Framework & Architecture

| Item | Finding |
|---|---|
| Website Stack | Static HTML5, CSS3, vanilla JavaScript (no React, Vite, Next.js, or bundler) |
| `package.json` | Not present (no Node.js build step required) |
| `vercel.json` | Not present (to be created during migration) |
| Production Website Root | `docs/` |
| Build Command | None (static files served directly from `docs/`) |
| Output Directory | `docs` |
| Framework Preset | `Other` (Static Site) |
| `.github/workflows/` | Not present (zero GitHub Actions workflow conflicts) |
| Root Mirrors | Root directory also contains older/mirrored HTML files (`index.html`, `about/`, `features/`, etc.) used historically before GitHub Pages switched to `/docs`. **Do not delete** without verifying no external references depend on them. |

---

## 2. Public Routes & Files in `docs/`

Total HTML files in `docs/`: **15**

| File Path | Title Length | Meta Description Length | Canonical | Robots Meta | Status |
|---|---|---|---|---|---|
| `index.html` | 51 chars | 163 chars | Present | `index, follow, max-image-preview:large, max-snippet:-1, max-video-preview:-1` | Indexable |
| `download/index.html` | 59 chars | 156 chars | Present | `index, follow, max-image-preview:large` | Indexable |
| `features/index.html` | 65 chars | 150 chars | Present | `index, follow, max-image-preview:large` | Indexable |
| `music-discovery/index.html` | 57 chars | 143 chars | Present | `index, follow, max-image-preview:large` | Indexable |
| `regional-indian-music/index.html` | 66 chars | 149 chars | Present | `index, follow, max-image-preview:large` | Indexable |
| `offline-music-player/index.html` | 64 chars | 154 chars | Present | `index, follow, max-image-preview:large` | Indexable |
| `blend.html` | 44 chars | 143 chars | Present | `index, follow, max-image-preview:large` | Indexable |
| `about/index.html` | 59 chars | 150 chars | Present | `index, follow, max-image-preview:large` | Indexable |
| `faq/index.html` | 63 chars | 158 chars | Present | `index, follow, max-image-preview:large` | Indexable |
| `guides/index.html` | 46 chars | 152 chars | Present | `index, follow, max-image-preview:large` | Indexable |
| `guides/discovering-regional-indian-music/index.html` | 50 chars | 139 chars | Present | `index, follow, max-image-preview:large` | Indexable |
| `guides/how-offline-music-libraries-work-android/index.html` | 49 chars | 146 chars | Present | `index, follow, max-image-preview:large` | Indexable |
| `privacy-policy/index.html` | 40 chars | 143 chars | Present | `index, follow` | Indexable |
| `open.html` | 34 chars | 0 chars | Absent | `noindex, nofollow` | Redirect helper (expected) |
| `googled1486db2bf7326d0.html` | 0 chars | 0 chars | Absent | default | GSC verification file (expected) |

Additional key static files in `docs/`:
- `docs/assets/css/site.css`
- `docs/assets/icons/` (`app_icon.png`, `app_icon.webp`, `app_logo.png`)
- `docs/assets/images/` (`mascot_avatar.png`, `mascot_full_body.png`)
- `docs/assets/screenshots/` (includes `playstore_*.png/.webp`, `promo_*.jpg`, `feature_1..5*.png`, `whatsplay_feature_showcase_banner.png`, `whatsplay_showcase_banner.png`, `github_social_preview.png/.webp`)
- `docs/downloads/WhatsPlay.apk` (`v1.0.21+22`, `33184154` bytes, SHA256 `f16789df0f6310949456038ad67bfbab10a752de4c3a8f7d0d9325c82db32358`)
- `docs/version.json`
- `docs/sitemap.xml` (13 canonical URLs, `lastmod: 2026-12-10`)
- `docs/robots.txt` (allows `*` and AI crawlers, points to sitemap)
- `docs/llms.txt`, `docs/llms-full.txt`, `docs/PROJECT_OVERVIEW.md`

---

## 3. SEO & Link Validation Results

| Check | Result |
|---|---|
| Duplicate `<title>` tags | **PASS** (`0` duplicates) |
| Duplicate meta descriptions | **PASS** (`0` duplicates) |
| Unexpected `noindex` directives | **PASS** (only `open.html` redirect helper is `noindex, nofollow`) |
| JSON-LD syntax validity | **PASS** (`0` parse errors across all HTML files) |
| Broken local relative `href` / `src` | **PASS** (`0` broken links) |
| Root-relative `/Whats_play/` `href` / `src` | **PASS** (`0` found — all local links and assets are relative!) |
| `sitemap.xml` matches canonical pages | **PASS** (13/13 canonical HTML pages listed) |
| `robots.txt` blocks crawlers | **PASS** (`Allow: /`) |

---

## 4. Base-Path & Domain Findings

- **Internal links & assets**: Already use relative paths, so serving `docs/` at Vercel's root `/` will not break CSS, images, screenshots, or navigation links.
- **Absolute SEO URLs**: There are **169** occurrences of `https://nikhilxrstudio-ctrl.github.io/Whats_play/` across 18 files in `docs/` (`canonical`, `og:url`, `og:image`, `twitter:image`, JSON-LD, `sitemap.xml`, `robots.txt`, `version.json`, `llms-full.txt`).
- **Decision**: Because the final Vercel production domain (custom domain vs `*.vercel.app` subdomain) has not yet been assigned, **these absolute URLs are intentionally preserved** during this setup phase to avoid introducing invalid/unverified domains into canonicals, Open Graph tags, or `sitemap.xml`. Once the production Vercel domain is confirmed, update those 169 references in one step using the checklist in `VERCEL_DEPLOYMENT_CHECKLIST.md`.
- **Android App Coupling (IMPORTANT)**: `android/app/src/main/AndroidManifest.xml` (App Links) and `lib/services/app_update_service.dart` (in-app update `version.json` / APK URL) also reference `nikhilxrstudio-ctrl.github.io/Whats_play`. Do not disable GitHub Pages until the app update endpoint and App Links are also migrated or redirected.

---

## 5. Risks & Mitigations

| Risk | Mitigation |
|---|---|
| Duplicate content across GitHub Pages and Vercel | Keep GitHub Pages temporarily as rollback; once Vercel production domain is verified, update canonicals/sitemap to the single production domain and disable GitHub Pages or redirect to it. |
| Old `/Whats_play/...` links hitting Vercel | Add permanent redirects in `vercel.json` for `/Whats_play` → `/` and `/Whats_play/:path*` → `/:path*`. |
| `.html` route handling (`blend.html`, `open.html`) | Do not enable `cleanUrls` or `trailingSlash: true` globally in `vercel.json` so `/blend.html` and directory URLs (`/download/`, `/features/`, etc.) continue serving identically. |
| APK download caching | Set short `max-age=300, must-revalidate` and proper Android MIME type on `/downloads/WhatsPlay.apk`, and `max-age=60` on `/version.json`. |
