# Whats Play — Google Search Console URL List

**Production Base URL:** `https://whats-play-web.vercel.app/`  
**Sitemap URL:** `https://whats-play-web.vercel.app/sitemap.xml`  
**Plain-Text Checklist:** `docs/seo/google-indexing-urls.txt`  
**Audit Date:** 2026-12-11

---

## A. Complete Indexing URL List (15 Valid Canonical Pages)

| No. | Production URL | Page Name | Priority | HTTP Status (Live) | Indexability | Sitemap |
|---:|---|---|---|---|---|---|
| 1 | `https://whats-play-web.vercel.app/` | Home | High (1.0) | `200` (LIVE PASS) | Indexable | Included |
| 2 | `https://whats-play-web.vercel.app/download/` | Download APK | High (0.9) | `200` (LIVE PASS) | Indexable | Included |
| 3 | `https://whats-play-web.vercel.app/features/` | Features | High (0.9) | `200` (LIVE PASS) | Indexable | Included |
| 4 | `https://whats-play-web.vercel.app/music-player-without-ads/` | Music Player Without Ads | High (0.8) | `404` (PENDING DEPLOY) | Indexable (LOCAL PASS) | Included |
| 5 | `https://whats-play-web.vercel.app/offline-music-player/` | Offline Music Player | High (0.8) | `200` (LIVE PASS) | Indexable | Included |
| 6 | `https://whats-play-web.vercel.app/music-discovery/` | Music Discovery | Medium (0.8) | `200` (LIVE PASS) | Indexable | Included |
| 7 | `https://whats-play-web.vercel.app/regional-indian-music/` | Regional Indian Music | Medium (0.8) | `200` (LIVE PASS) | Indexable | Included |
| 8 | `https://whats-play-web.vercel.app/music-player-alternatives/` | Music Player Alternatives | Medium (0.7) | `404` (PENDING DEPLOY) | Indexable (LOCAL PASS) | Included |
| 9 | `https://whats-play-web.vercel.app/blend.html` | Live Blends | Medium (0.7) | `200` (LIVE PASS) | Indexable | Included |
| 10 | `https://whats-play-web.vercel.app/about/` | About | Medium (0.7) | `200` (LIVE PASS) | Indexable | Included |
| 11 | `https://whats-play-web.vercel.app/faq/` | FAQ | Medium (0.7) | `200` (LIVE PASS) | Indexable | Included |
| 12 | `https://whats-play-web.vercel.app/guides/` | Guides Hub | Medium (0.7) | `200` (LIVE PASS) | Indexable | Included |
| 13 | `https://whats-play-web.vercel.app/guides/discovering-regional-indian-music/` | Guide: Regional Indian Music | Medium (0.7) | `200` (LIVE PASS) | Indexable | Included |
| 14 | `https://whats-play-web.vercel.app/guides/how-offline-music-libraries-work-android/` | Guide: Offline Music Libraries | Medium (0.7) | `200` (LIVE PASS) | Indexable | Included |
| 15 | `https://whats-play-web.vercel.app/privacy-policy/` | Privacy Policy | Low (0.4) | `200` (LIVE PASS) | Indexable | Included |

---

## B. High-Priority URLs (Request Indexing First)
1. `https://whats-play-web.vercel.app/`
2. `https://whats-play-web.vercel.app/download/`
3. `https://whats-play-web.vercel.app/music-player-without-ads/` *(after Vercel deploys `08473e5`)*
4. `https://whats-play-web.vercel.app/offline-music-player/`
5. `https://whats-play-web.vercel.app/features/`

## C. Medium-Priority URLs
- `https://whats-play-web.vercel.app/music-discovery/`
- `https://whats-play-web.vercel.app/regional-indian-music/`
- `https://whats-play-web.vercel.app/music-player-alternatives/` *(after Vercel deploys `08473e5`)*
- `https://whats-play-web.vercel.app/blend.html`
- `https://whats-play-web.vercel.app/about/`
- `https://whats-play-web.vercel.app/faq/`
- `https://whats-play-web.vercel.app/guides/`
- `https://whats-play-web.vercel.app/guides/discovering-regional-indian-music/`
- `https://whats-play-web.vercel.app/guides/how-offline-music-libraries-work-android/`
- `https://whats-play-web.vercel.app/privacy-policy/`

## D. Excluded URLs / Resources
| Resource | Reason Excluded |
|---|---|
| `docs/open.html` | Deep-link redirect helper (`noindex, nofollow`) |
| `docs/googled1486db2bf7326d0.html` | Google Search Console site verification file |
| `docs/assets/**` (CSS, PNG, WebP, JPG) | Static assets (not HTML pages) |
| `docs/downloads/WhatsPlay.apk` | Binary Android installer |
| `docs/version.json`, `docs/sitemap.xml`, `docs/robots.txt` | Machine-readable config/data files |
| `docs/llms.txt`, `docs/llms-full.txt`, `docs/PROJECT_OVERVIEW.md` | Non-HTML text/markdown documentation |
| `docs/seo/google-indexing-urls.txt` | Plain-text indexing checklist |

## E. Sitemap Submission
Submit this exact URL in Google Search Console → **Sitemaps**:
```
https://whats-play-web.vercel.app/sitemap.xml
```

## F. Step-by-Step Google Search Console Instructions
1. Ensure Vercel has deployed commit **`08473e5`** (so `/robots.txt`, `/sitemap.xml`, `/music-player-without-ads/`, and `/music-player-alternatives/` serve the Vercel domain with HTTP `200`).
2. Open [Google Search Console](https://search.google.com/search-console) and add/select the URL-prefix property **`https://whats-play-web.vercel.app/`**.
3. Verify ownership (using `/googled1486db2bf7326d0.html` or the HTML tag).
4. Go to **Sitemaps** → enter `sitemap.xml` → click **Submit**.
5. Use **URL Inspection → Test Live URL → Request Indexing** on the 5 High-Priority URLs first, then the remaining Medium-Priority URLs as needed.
6. Note: HTTP `200` confirms crawlability only; live Google indexing and rankings must be monitored inside Search Console over time.
