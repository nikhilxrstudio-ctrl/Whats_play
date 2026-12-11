# Whats Play Music Player — Post-Deployment SEO Checklist

**Production URL:** `https://whats-play-web.vercel.app/`

---

## 1. Deploy Changes to Vercel
1. Commit and push all updated `docs/` files and reports to `main` (Vercel auto-deploys).
2. Confirm the Vercel deployment status is **Ready**.

---

## 2. Verify Live URLs & Headers
Run or check in browser after deployment:
- [ ] `https://whats-play-web.vercel.app/` → HTTP `200`
- [ ] `https://whats-play-web.vercel.app/music-player-without-ads/` → HTTP `200`
- [ ] `https://whats-play-web.vercel.app/music-player-alternatives/` → HTTP `200`
- [ ] `https://whats-play-web.vercel.app/download/` → HTTP `200`
- [ ] `https://whats-play-web.vercel.app/sitemap.xml` → HTTP `200`, `application/xml`, 15 URLs
- [ ] `https://whats-play-web.vercel.app/robots.txt` → HTTP `200`, points to `https://whats-play-web.vercel.app/sitemap.xml`
- [ ] `https://whats-play-web.vercel.app/version.json` → HTTP `200`, `apk_url` points to Vercel
- [ ] `https://whats-play-web.vercel.app/downloads/WhatsPlay.apk` → downloads `33,184,154` bytes
- [ ] `https://whats-play-web.vercel.app/Whats_play/download/` → `301` redirect to `/download/`
- [ ] Missing URL (e.g. `/does-not-exist-404`) → HTTP `404`

---

## 3. Google Search Console Setup & Monitoring
1. Open [Google Search Console](https://search.google.com/search-console).
2. Add property: **`https://whats-play-web.vercel.app/`** (URL-prefix property).
3. Verify ownership using `docs/googled1486db2bf7326d0.html` (already deployed at `/googled1486db2bf7326d0.html`) or the HTML meta tag.
4. Go to **Sitemaps** and submit: `sitemap.xml`.
5. Use **URL Inspection → Test Live URL → Request Indexing** for:
   - `/`
   - `/download/`
   - `/music-player-without-ads/`
   - `/music-player-alternatives/`
   - `/offline-music-player/`
6. Monitor weekly:
   - Impressions, clicks, CTR, average position
   - Indexed vs excluded pages
   - Queries for `Whats Play Music Player`, `ad-free music player`, `offline music player`, and regional Indian terms
   - APK download events

---

## 4. Follow-Up Cleanup (Optional)
- Update `scripts/release.sh` to output `https://whats-play-web.vercel.app` for future releases so new releases don't overwrite `docs/` back to `github.io/Whats_play`.
- Update `lib/services/app_update_service.dart` and `android/app/src/main/AndroidManifest.xml` in your next app release so in-app updates and App Links also use `whats-play-web.vercel.app`.
- Once Vercel + app updates are live, disable GitHub Pages (`Settings → Pages → None`) to avoid duplicate content.
