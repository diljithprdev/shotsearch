# Shotsearch — Project Plan

**Offline search for your screenshots and receipts.** A pure Flutter mobile app (Android first, iOS later from the same codebase): it OCRs images on-device, indexes the text into SQLite FTS5, and lets you find any screenshot by typing a word inside it. No backend, no accounts, no internet.

> Saved in Plan mode. The actual project folder will be `/home/container/Shotsearch` once we switch to build mode.

---

## 1. Goals

- **Portfolio project** for a full-stack / mobile developer role: treat the repo like a product (README with demo GIF, tests, GitHub Actions building the APK, tagged releases).
- **Learning project**: the owner has "some basics" and wants to be taught while building. Each session = short lesson -> small change -> verify (test, build, or phone test). Keep a `docs/LEARNING.md` in the repo with concept notes + interview angles.

## 2. Product

**One-liner:** An offline search engine for your screenshots and receipts: the app reads the text inside your images on the phone, builds a search index, and lets you type a word to instantly find the picture it appeared in.

**User journey**
1. Install and open -> Welcome screen explains privacy -> "Allow photos" -> OS permission dialog.
2. App indexes screenshots in the background with progress ("Indexing 34 of 210..."). Already-indexed images are searchable immediately.
3. Type a query (e.g. `upi`, `order 4821`) -> results with thumbnails and highlighted snippets -> tap for full image + extracted text.

## 3. Pages (5)

| # | Page | Contents |
|---|---|---|
| 1 | **Welcome / Permission** | First launch until permission granted. Privacy promise, "Allow photos" button |
| 2 | **Search (Home)** | Search bar + 4 states: indexing banner, empty (nothing indexed), results (snippet, date, relevance/newest sort), no results. Search-as-you-type, debounced |
| 3 | **Image Detail** | Full image with pinch-zoom, full extracted text, "Copy text" button |
| 4 | **Index Status** | Progress bar, indexed/pending/failed counts, "Scan again", last scan time |
| 5 | **Settings** | Privacy statement, include-other-albums toggle, index status link, re-index everything, version |

No splash page (OS handles it).

## 4. Features

**v1 (must-have)**
- On-device OCR of screenshots, fully offline, no internet permission in release manifest
- Automatic scanning: find screenshots in gallery, index new ones, skip unchanged, remove entries for deleted images
- Incremental indexing with visible progress; resumes after app close
- Instant search-as-you-type, ranked by relevance (BM25), highlighted snippets
- Result list with thumbnails + dates
- Image detail with full extracted text + copy
- Index status screen with manual "Scan again"
- Best-effort background refresh (Android WorkManager; iOS when OS allows)
- Include other albums (e.g. "Receipts") — receipts are just images in the same pipeline

**Later (not v1)**
- Filters: date range, album, screenshots-only/receipts-only
- Exact phrase search / prefix tuning
- More OCR languages (Hindi, Malayalam, etc.)
- Share an image to the app to OCR immediately
- Receipt parsing (amounts, merchant names) — separate project

**Out of scope:** accounts, cloud sync, analytics, ads, editing, PDFs, web version.

## 5. Tech stack

| Piece | Choice | Why |
|---|---|---|
| UI | Flutter + Material 3 | One codebase for Android + iOS; custom theme from DESIGN.md |
| State | Simple (setState / ValueNotifier; Riverpod only if it earns its keep) | Keep dependencies small |
| OCR | `google_mlkit_text_recognition` (bundled artifact) | On-device, offline, Android + iOS. NOT `play-services-mlkit-text-recognition` (downloads model) |
| Gallery | `photo_manager` | Handles Android 13+ READ_MEDIA_IMAGES, Android 14 partial access, iOS photo library, screenshots, thumbnails |
| Database | `drift` + `sqlite3_flutter_libs` | Bundles modern SQLite on both platforms -> FTS5 + `trigram` tokenizer guaranteed; testable on Linux in-memory |
| Search | SQLite FTS5: `bm25()` ranking, `snippet()` highlights | Millisecond searches; no full scan |
| Background | `workmanager` (Android periodic) + scan on app resume | Best-effort; OS-constrained |
| Font | Schibsted Grotesk (OFL), bundled TTF (400/500/700) | Matches reference design, stays offline |
| Tests | Dart unit tests (drift in-memory + fake OCR/media), widget tests | CI needs no device |
| CI | GitHub Actions: `flutter analyze`, `flutter test`, `flutter build apk` | Release APK on tags |

## 6. Architecture

```
UI (screens & widgets)
  -> Repositories: IndexRepository, SearchRepository
       -> Services behind interfaces (fakeable in tests):
            MediaSource  (photo_manager)
            OcrService   (ML Kit)
            Database     (drift + FTS5)
  -> Background: WorkManager / on-resume scan
```

**Indexing a screenshot**
1. Scanner asks the photo library what images changed since last scan (Android MediaStore / iOS PhotoKit).
2. New/changed screenshot -> ML Kit OCR returns text.
3. Save row in `images` (status done) + text in `images_fts`.

**Searching**
1. Query -> FTS5 MATCH query (prefix support).
2. SQLite returns matches ranked by BM25 with a snippet of surrounding text.
3. UI shows snippet with highlighted words + thumbnail.

**Database (3 tables)**

| Table | Holds |
|---|---|
| `images` | id, asset_id (unique), taken_at, modified_at, width, height, status (pending/done/failed), indexed_at |
| `images_fts` | FTS5 virtual table: `text`, `image_id UNINDEXED` (consider `trigram` tokenizer for substring/receipt numbers) |
| `meta` | key/value: last_scan_at, schema version, settings |

**Design principles**
- Offline by design: bundled OCR model, no network code, release manifest has no `INTERNET` permission; CI test asserts this (debug manifest has it for hot reload — ignore debug).
- Never lose progress: each processed image saved immediately; closing mid-scan resumes.
- Gallery is source of truth; index is disposable and rebuildable.
- Testable core: OCR + gallery behind interfaces; tests use fakes.

## 7. Offline guarantees

- Release APK must NOT contain `android.permission.INTERNET` -> add CI/test check on the **release** merged manifest.
- Plugins may inject INTERNET via manifest merging -> strip with `tools:node="remove"` and verify.
- Demo on phone in airplane mode.
- iOS has no manifest permission gate; offline rests on shipping no networking code + airplane-mode verification.
- ML Kit is closed-source Google code; bundled SDK is documented on-device and needs no network; "no bytes leave the device" is enforced at OS permission level.

## 8. Honest caveats / risks

- **Background is best-effort**: Android WorkManager periodic has 15-min minimum and battery constraints; iOS BGAppRefreshTask is opportunistic. Reliable path = incremental scan on app open/resume.
- **iOS is code-compatible, not verified here**: needs Info.plist permission strings, CocoaPods, signing, a Mac to build. Can add an unsigned macOS CI job; someone with a Mac must confirm.
- **No emulator/KVM in this container**: verification = `flutter analyze`, tests, `flutter build apk`. Demo GIF recorded by owner on Android phone.
- **Flutter CLI currently fails**: `Error: Unable to find git in your PATH.` First task: extract git (+deps) from Ubuntu .deb into `/home/container/tools` (no root), verify `flutter --version`. Web SDK artifacts already cached.
- **Receipts**: just more images in v1; thermal-paper accuracy lower than screenshots.
- **Name availability** on GitHub/Play Store not yet checked.

## 9. Build sessions

| Session | Do | Learn |
|---|---|---|
| 1. Toolchain | git into tools, `flutter doctor`, create project, run template test, first APK on phone | What Flutter is, project folders, APK |
| 2. First screen | Theme from DESIGN.md + Welcome + Search/Results screens with mock data | Widgets, widget tree, layout, state |
| 3. Storage | drift + FTS5 schema, sample rows, search | Tables, full-text index, tokenizer, BM25 |
| 4. OCR | ML Kit on a single image, show text | Permissions, async/await, plugins, on-device model |
| 5. Gallery + indexing | photo_manager scan, OCR each, progress bar, save to DB | MediaStore/PhotoKit, incremental indexing, dedupe |
| 6. Real search | Connect UI to DB, thumbnails, snippets, image detail | Layers: UI -> repository -> DB |
| 7. Background + polish | WorkManager periodic, empty/loading/error states, tests | Background limits, fakes, error handling |
| 8. Ship | GitHub Actions, README, demo GIF, tag release | CI/CD, release builds, presenting the project |

**Session 1 prep for owner:** Android phone with "install unknown apps" allowed; GitHub account only needed by Session 8.

## 10. Naming

- App display name: **Shotsearch**
- Dart package: `shotsearch`; Android applicationId / iOS bundle ID placeholder `com.shotsearch.app`
- DB file: `shotsearch.db`; GitHub repo: `Shotsearch`

## 11. Files in this plan folder

- `PLAN.md` — this file
- `DESIGN.md` — design tokens, typography, screen copy extracted from the reference boards
- `PROMPT.md` — phased prompt to paste into Claude / Claude Code
- `reference-designs.html` — original reference design file (copy of the uploaded HTML)
