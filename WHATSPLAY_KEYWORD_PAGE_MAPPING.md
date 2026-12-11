# Whats Play Music Player — Keyword-to-Page Mapping

**Date:** 2026-12-11  
**Production Domain:** `https://whats-play-web.vercel.app/`

Each distinct search intent maps to **one primary landing page** to avoid keyword cannibalization.

| Route | Status | Primary Keyword / Intent | Secondary Keywords |
|---|---|---|---|
| `/` | Existing | `Whats Play Music Player` | `WhatsPlay Music Player`, `free Android music player`, `free music app India` |
| `/download/` | Existing | `Whats Play APK download` | `WhatsPlay latest version`, `Whats Play Android app download` |
| `/features/` | Existing | `Whats Play features` | `background music player Android`, `plain-text lyrics`, `custom app fonts` |
| `/music-discovery/` | Existing | `Android music discovery app` | `India Top 50 charts`, `new releases discovery`, `genre search` |
| `/regional-indian-music/` | Existing | `regional Indian music app` | `Bollywood music app`, `Punjabi music streaming`, `Gujarati music app`, `Hindi songs` |
| `/offline-music-player/` | Existing | `offline music player Android` | `play downloaded music offline`, `SQLite playlists`, `offline music library` |
| `/music-player-without-ads/` | **NEW** | `music player without ads` | `ad-free music player Android`, `no ads music app`, `guest mode music player` |
| `/music-player-alternatives/` | **NEW** | `music player alternatives Android` | `open source music app alternative`, `independent alternative to streaming apps` |
| `/blend.html` | Existing | `live blend music room` | `listen to music with friends`, `shared music queue` |
| `/about/` | Existing | `about Whats Play Music Player` | `open source Flutter music app`, `MVVM music app architecture` |
| `/faq/` | Existing | `Whats Play FAQ` | `is Whats Play free`, `does Whats Play show ads`, `how offline works` |
| `/guides/` | Existing | `Android music guides` | `music app tutorials`, `offline listening guides` |
| `/guides/discovering-regional-indian-music/` | Existing | `discover regional Indian music` | `Bollywood vs Punjabi vs Gujarati music` |
| `/guides/how-offline-music-libraries-work-android/` | Existing | `how offline music libraries work` | `SQLite offline audio caching`, `private sandbox audio storage` |
| `/privacy-policy/` | Existing | `Whats Play privacy policy` | `app data handling`, `permissions disclosure` |

## Evaluated & Intentionally NOT Created (Anti-Cannibalization)
- `/free-music-player/` — overlaps directly with `/` (`free Android music player`).
- `/android-music-player/` — overlaps directly with `/` and `/features/`.
- `/music-player-app-download/` — overlaps directly with `/download/`.
- `/music-player-features/` — overlaps directly with `/features/`.
- `/local-music-player/` — deferred because Whats Play plays **in-app downloaded tracks**, not automatic external MP3 folder scanning.
