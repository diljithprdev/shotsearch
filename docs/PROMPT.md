# Prompt to paste into Claude (Claude Code inside the project folder works best)

```text
Build a Flutter mobile app (Android first, keep iOS-compatible) called "Shotsearch": an offline search engine for screenshots and receipts. It OCRs images on-device and indexes the text into SQLite FTS5 so users can instantly search their screenshots by the words inside them.

Hard constraints:
- Fully offline at runtime: no backend, no analytics, no network calls. The release Android manifest must NOT contain android.permission.INTERNET (debug manifest is fine).
- OCR: google_mlkit_text_recognition (the bundled on-device model, NOT the play-services variant).
- Gallery: photo_manager (screenshots via MediaStore on Android, PhotoKit on iOS).
- Database: drift + sqlite3_flutter_libs with an FTS5 virtual table; use bm25() for ranking and snippet() for highlighted matches.
- Background indexing: workmanager periodic task on Android + incremental scan on app resume.
- Material 3, follows system light/dark, clean minimal UI. Keep dependencies minimal.
- Follow the design reference: bg #F6F8F6, surface #FFFFFF, primary #0E5A48, tint #E5EFEB, ink #10201B, muted #51615B, border #DCE4E0, highlight #FFE24A; dark: bg #0E1513, surface #17211E, raised #1E2D28, primary #7FD6BC, ink #E8EFEC, muted #A3B4AD, border #2A3833. Font Schibsted Grotesk (400/500/700, bundle the TTFs). 14px radius, 52px primary button, 20px side padding, 36px headline.

Pages:
1. Welcome/Permission: shown until photo permission is granted; receipt illustration, headline "Find any screenshot by what it says", privacy card "Your photos never leave this phone. The app has no internet access.", "Allow photos" button.
2. Search (Home): search bar; four states — indexing progress banner ("Indexing 34 of 210…" with percent and note), empty state ("What do you remember?" + suggestion chips invoice / OTP / ticket / wifi), results (header "N matches", sort chips Relevance / Newest, rows with title, highlighted snippet, date), no-results state ("No matches for …", "Open settings" button). Search as you type (debounced).
3. Image Detail: full image with pinch-zoom, "Text in this image" section with full extracted text, "Copy text" button.
4. Index Status: "N of M screenshots are searchable", progress bar, Indexed / Pending / Failed counts, "Last scan …", "Scan again" button.
5. Settings: "Everything stays on this phone" privacy block, "Include other albums" toggle, "Index status" row, "Re-index everything" row, version row.

Architecture: UI → repositories → services behind interfaces (OcrService, MediaSource, Database) so the indexer and search can be unit-tested with fakes. Tables: images (id, asset_id unique, taken_at, modified_at, status, width, height), images_fts (FTS5: text, image_id unindexed), meta (key, value).

Work in phases and STOP after each phase so I can review:
Phase 1 — project scaffold + theme + all 5 screens with realistic mock data (no real OCR/DB yet).
Phase 2 — drift schema, FTS5 search, repository, unit tests.
Phase 3 — ML Kit OCR + photo_manager + incremental indexer with progress.
Phase 4 — background work, widget tests, GitHub Actions (analyze, test, build APK, check no INTERNET permission in release manifest), README.

Start with Phase 1 only. Tell me the files you created and how to run it.
```
