# Vercel Deployment Checklist — Whats Play Music Player

Follow these exact steps to deploy `nikhilxrstudio-ctrl/Whats_play` to Vercel safely without breaking SEO, downloads, or GitHub.

---

## Step 1: Import Repository into Vercel
1. Go to [https://vercel.com/new](https://vercel.com/new) and sign in with GitHub.
2. Click **Import** next to **`nikhilxrstudio-ctrl/Whats_play`**.
3. Configure project settings:
   - **Framework Preset:** `Other`
   - **Root Directory:** `./` (leave as repository root so Vercel reads `vercel.json`)
   - **Build Command:** *(leave empty)*
   - **Output Directory:** `docs`
   - **Install Command:** *(leave empty)*
   - **Environment Variables:** None required (pure static website).
4. Click **Deploy**.
   - Production branch: `main` (auto-deploys on every push to `main`).
   - Preview deployments: auto-created for all other branches / pull requests.

---

## Step 2: Verify the Live Preview / Production Deployment
Before changing domains or disabling GitHub Pages, open your Vercel URL (`https://<your-project>.vercel.app`) and verify:
- [ ] Homepage (`/`) loads with CSS, icons, mascot images, and all screenshots.
- [ ] Feature Highlights Showcase (5 cards) shows 3 in row 1 and 2 centered in row 2 on desktop.
- [ ] All routes return HTTP `200`:
  - `/`, `/download/`, `/features/`, `/music-discovery/`, `/regional-indian-music/`, `/offline-music-player/`, `/blend.html`, `/about/`, `/faq/`, `/guides/`, `/guides/discovering-regional-indian-music/`, `/guides/how-offline-music-libraries-work-android/`, `/privacy-policy/`
- [ ] `/downloads/WhatsPlay.apk` downloads cleanly (`33,184,154` bytes, Android APK MIME type).
- [ ] `/version.json` returns `v1.0.21+22`.
- [ ] `/sitemap.xml` returns `Content-Type: application/xml; charset=utf-8`.
- [ ] `/robots.txt` returns `Content-Type: text/plain; charset=utf-8`.
- [ ] `/Whats_play/download/` 301-redirects to `/download/`.
- [ ] Missing route (e.g. `/does-not-exist-404`) returns HTTP `404`.
- [ ] Zero console errors in browser DevTools.

---

## Step 3: Connect Custom Domain (Optional) & SSL
1. In Vercel Project → **Settings → Domains**, add your custom domain (e.g., `whatsplay.app` and `www.whatsplay.app`).
2. Add the DNS records Vercel shows at your domain registrar:
   - Apex domain (`@`): `A` record → `76.76.21.21` (or the exact IP shown in your Vercel dashboard)
   - `www` subdomain: `CNAME` record → `cname.vercel-dns.com` (or the exact target shown in your Vercel dashboard)
3. Wait for DNS propagation and confirm Vercel shows **Valid Configuration** with automatic **HTTPS / SSL**.

---

## Step 4: Switch Canonical & Absolute SEO URLs to Final Domain
Once your final Vercel domain (e.g. `https://YOUR_DOMAIN/`) is live and verified:
1. Replace `https://nikhilxrstudio-ctrl.github.io/Whats_play/` with `https://YOUR_DOMAIN/` across the 18 files in `docs/` (`canonical`, `og:url`, `og:image`, `twitter:image`, JSON-LD, `sitemap.xml`, `robots.txt`, `version.json`, `llms-full.txt`).
2. Update `scripts/release.sh` so future releases write the new domain to `docs/version.json`, `README.md`, and HTML pages.
3. Update `lib/services/app_update_service.dart` (in-app update `version.json` URL) and `android/app/src/main/AndroidManifest.xml` (App Links host) in a follow-up app release.
4. Commit and push to `main` (Vercel auto-deploys).

---

## Step 5: Google Search Console After Migration
1. Add and verify your new production URL-prefix/domain property in Google Search Console (note: `docs/googled1486db2bf7326d0.html` is already included).
2. Submit `https://YOUR_DOMAIN/sitemap.xml`.
3. Inspect the homepage URL → **Test Live URL** → **Request Indexing**.
4. Monitor **Pages / Indexing** and **Search Performance** over 2–4 weeks.

---

## Step 6: Prevent Duplicate Content (Disable Old GitHub Pages)
Only **after** Steps 2–5 are verified (and app updates point to the new domain):
1. In GitHub repo → **Settings → Pages → Build and deployment**, set **Source** to **None** (or keep a temporary redirect strategy) so Google does not see duplicate live copies on both `github.io` and Vercel.
2. Keep the GitHub repository itself intact — all code, commits, tags, and releases stay in GitHub.
