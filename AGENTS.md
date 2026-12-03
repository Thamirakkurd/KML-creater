# AGENTS.md — BIM KML & Tracker Generator

Guidance for AI agents (MiniMax Code / Claude Code / Codex) working in this repository.

## What this project is

An Android app that converts Excel and CSV coordinate tables into Google Earth `.kml` files and
filtered Excel trackers. Package and application id: `com.bim.kmlgenerator`.
Root project name: `BIMKMLGenerator`.

## Architecture: this is a WebView app

Nearly everything lives in two files:

- `app/src/main/assets/index.html` — the entire UI **and all application logic**: file parsing
  (xlsx/xls/csv), automatic lat/lon column detection, name/description column selection, the
  searchable multi-value filters, the live row preview, the Leaflet map with box/lasso selection,
  and the KML/xlsx export. ~965 lines. Start here for almost every feature.
- `app/src/main/java/com/bim/kmlgenerator/MainActivity.java` — the native shell, ~190 lines:
  WebView setup, edge-to-edge window handling, the file picker
  (`WebChromeClient.onShowFileChooser` → `ACTION_GET_CONTENT`), and the `AndroidBridge` class that
  exposes `saveFile(base64Data, filename, mimeType)` to JavaScript via `@JavascriptInterface`,
  writing the decoded bytes to the device's Downloads folder through `MediaStore`.

There is no Kotlin source and no native business logic. `app/build.gradle` still carries a leftover
`kotlin-bom` platform dependency with no Kotlin plugin applied — harmless, but removable.

## UI system

The page is styled by a **self-contained CSS design system** in `index.html` — there is no Tailwind and
no CSS framework. Do not reintroduce utility-class frameworks.

- **Tokens** live in `:root` as custom properties (`--ink`, `--glass-*`, `--accent`, `--radius`,
  `--blur`, easings) with a light-mode override block under `@media (prefers-color-scheme: light)`.
  Change the palette there, never per component.
- **Dark is the default look**; light mode is the automatic variant.
- **`.glass`** is the one surface primitive: translucent gradient fill + `backdrop-filter: blur()`
  + hairline border + inset top highlight + layered shadow + a `::after` specular sheen. A
  `@supports not (backdrop-filter: …)` block raises the opacity for old WebViews so text stays
  legible — keep that fallback when adding surfaces.
- **Layout**: a sticky glass topbar, a segmented glass switcher between *Map* and *Columns &
  Filters* (the `.seg` component with a sliding `.seg-thumb`), and a fixed floating `.dock` that holds
  the live row count plus the two export actions. The page keeps `padding-bottom` so nothing hides
  behind the dock.
- **Motion** is springy and centralized in the `--spring` / `--ease` tokens; everything collapses under
  `@media (prefers-reduced-motion: reduce)`.
- **Every DOM id is load-bearing** — the JavaScript looks them up by id. Keep them stable when
  restyling; only classes should change.

## Build and run

- Android Gradle Plugin `8.5.2`, Gradle `8.7` (wrapper included), JDK `17`.
- `compileSdk`/`targetSdk` 34, `minSdk` 24, `applicationId` com.bim.kmlgenerator.
- Build: `./gradlew assembleDebug` → `app/build/outputs/apk/debug/app-debug.apk`.
- No emulator-free test suite exists yet; `assembleDebug` plus a manual smoke test on a device is
  the current verification path.

## Release

- `.github/workflows/build-apk.yml` runs on tags `v*` (or manual dispatch): `gradle assembleDebug`
  → renames the APK to `BIM-KML-Generator.apk` → uploads it as an artifact → creates a GitHub Release.
- Released APKs are **debug-signed with the runner's ephemeral debug keystore**, which changes on every
  run. Installing a new release over an existing one therefore fails with a signature mismatch.
  See `RELEASING.md` for the fix.
- `versionCode` and `versionName` live in `app/build.gradle`. Bump them before tagging and keep them
  in sync with the tag; `versionCode` must strictly increase for upgrades to be accepted.

## Conventions

- Keep `index.html` self-contained: no bundler, no npm, no runtime network calls, no external assets.
- Leaflet and SheetJS are the only CDN dependencies; the layout itself must not depend on the network.
- The JS ↔ Java surface is intentionally tiny. Add native capability through a narrow, stable
  `@JavascriptInterface` method rather than by leaking objects into the page.
- Every export must end up in the phone's `Downloads` folder.
- `app/src/main/AndroidManifest.xml` currently requests `INTERNET` and `WRITE_EXTERNAL_STORAGE`
  (`maxSdkVersion 28`), sets `usesCleartextTraffic="true"` and `allowBackup="true"`. Prefer to keep
  the manifest as-is unless a task explicitly calls for a change.
- Match the existing code style in the file you are editing: 4-space indent in Java, 2-space in the
  embedded JavaScript, no external dependencies.
