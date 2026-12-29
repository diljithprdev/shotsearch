# Shotsearch

Shotsearch is an Android app that OCRs your screenshots on the phone and lets you search the words inside them. Receipts, order confirmations, bills, chat screenshots, whatever you saved and forgot about. Everything runs on device. The release build doesn't even have the internet permission.

## What it does

- Scans the screenshot album (or any albums you pick in Settings) with ML Kit's bundled text recogniser.
- Stores the recognised text in SQLite with FTS5, so search is instant and works with no connection.
- Shows results with the matched word highlighted, sorted by relevance or date.
- Lets you add a photo from the camera or pick an image file, and indexes it together with the rest.
- Suggests recent search chips and words that show up in more than one screenshot.
- Rescans in the background every few hours with WorkManager, and drops entries for screenshots you deleted.
- Light and dark themes.

## Screenshots

| Home | Search | Screenshot | Albums |
| --- | --- | --- | --- |
| <img src="docs/screenshots/home.png" width="200"> | <img src="docs/screenshots/search.png" width="200"> | <img src="docs/screenshots/detail.png" width="200"> | <img src="docs/screenshots/albums.png" width="200"> |

## Build and install

There's no Play Store listing. Build it from source:

```sh
flutter pub get
flutter build apk --release --flavor prod --dart-define=DEV_BUILD=false
```

The APK is written to `build/app/outputs/flutter-apk/app-prod-release.apk`.

Requirements: Flutter 3.50 or newer (Dart 3.14+), Android SDK 36, JDK 17 or newer.

There are two flavors:

| Flavor | Label | Package | Notes |
| --- | --- | --- | --- |
| `prod` | Shotsearch | `com.shotsearch.shotsearch` | What users install |
| `dev` | Shotsearch Dev | `com.shotsearch.shotsearch.dev` | Installs side by side, writes a debug log, adds "Share debug log" in Settings |

Dev build:

```sh
flutter build apk --release --flavor dev --dart-define=DEV_BUILD=true
```

Note: release builds are currently signed with the debug key, which is fine for sideloading but should be replaced with a real signing key before publishing anywhere.

## How it works

- `photo_manager` lists the gallery albums and their images. Screenshots is the default selection; Settings → Select albums stores the selection in the database.
- `google_mlkit_text_recognition` (Latin script) extracts text from each image. The model is bundled in the APK, so recognition works offline.
- The text is stored with `drift`/`sqlite3` in an FTS5 table. Searching uses `MATCH` and snippets come back with highlight markers.
- Suggestions come from committed searches (chip tap, keyboard search key, or opening a result) plus frequent words that appear in at least two indexed images.
- Camera images use `image_picker`; picked files use `file_picker`. Both are copied into the app's private storage and kept across rescans.
- A periodic `workmanager` task checks for new or removed screenshots in the background.
- The dev build writes a rotating log to its app-specific external folder and shares it with `share_plus`. The prod build has no log code path.

## Privacy

The release manifest explicitly removes `INTERNET` and `ACCESS_NETWORK_STATE`, so the app cannot send anything anywhere. There are no accounts, no analytics and no cloud sync. The OCR database, thumbnails and imported images live in the app's private internal storage, and uninstalling the app removes them.

The only network-capable dependency that ships is ML Kit's telemetry library, which is inert without the internet permission.

## Project layout

```
lib/
  main.dart            app entry, theme, routing
  state/app_state.dart scan, OCR queue, search, suggestions, imports
  data/app_database.dart   drift schema v3, FTS5 queries, migrations
  services/            OCR, gallery media source, file imports
  screens/             home/search, welcome, detail, status, settings, albums
  widgets/             shared UI pieces
test/                  unit and widget tests with fakes
android/               flavors, R8 rules, manifest tweaks
```

Run the checks with:

```sh
flutter analyze
flutter test
```

## Known limits

- Android first. The iOS project builds on paper but hasn't been tested on a device or simulator.
- OCR is Latin script only.
- Search matches words through FTS5, and the last word you type also matches as a prefix. There's no fuzzy matching, so typos won't find anything.
- The imported images live inside the app, not in your gallery. Clearing app data removes them.
