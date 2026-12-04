# Redesign brief — BIM KML & Tracker Generator UI

## Context

Android app (Java + WebView, single page). Users are civil engineers and site managers who
load an Excel/CSV of coordinate rows, filter it, and export KML for Google Earth or a filtered
tracker .xlsx. It is used outdoors on a phone, one-handed, often in bright daylight, and
sometimes at a desk. Data legibility beats decoration in every conflict.

## What is wrong with the current UI

The previous pass applied "liquid glass" as decoration rather than as a material, and it reads
as a generic AI-generated app. In `app/src/main/assets/index.html`:

1. **Aurora backdrop.** A `<div class="backdrop">` with three `.blob` elements — radial
   gradients under `filter: blur(64px)`, animated by `@keyframes drift` on 27s/31s/35s loops.
   Delete the element, the rules and the keyframes. The page background becomes a flat opaque
   colour.
2. **Grain overlay.** The `.grain` div with an SVG turbulence data-URI at 5% opacity. Delete.
3. **Blur everywhere.** Twelve `backdrop-filter` declarations (blur 10px-24px) across
   `.glass`, `.seg`, `.btn`, `.sheet`, `.toast` and `.map-hint`. Remove every one.
   Surfaces become opaque.
4. **Violet gradient accent.** `--accent: #6f8cff` with `--accent-2: #a874ff`, used as a
   gradient on buttons, the segmented thumb, the brand mark and the checkbox. Replace with ONE
   flat accent colour.
5. **Dark-first is wrong here.** The default (no `prefers-color-scheme` override) is currently
   dark, with 40%-opacity secondary text. Flip the default to light and keep dark as the
   automatic `prefers-color-scheme: dark` variant. Secondary text must be readable, not 40%
   opacity.
6. **Translucent data surfaces.** The column lists, filter rows and preview table sit on
   translucent panels with a moving background behind them. Table text must sit on an opaque
   background.
7. **Ambient motion.** The only motion allowed is motion that reports state: segmented thumb,
   sheet open/close, toast in/out, button press. No loops, no drifting, no pulsing, no glow.

## The target

A field instrument, not a consumer app.

- Flat opaque surfaces, 1px borders. One soft shadow, reserved for the floating dock.
- One accent colour, used only for the primary action, the active segment and the selected
  state. Everything else is greyscale.
- Light-first palette, dark as an automatic variant.
- Real data density: tighter type scale, smaller paddings, more rows visible per screen.
- Type: system UI stack, 11-15px scale, tabular numerals for counts.
- Tap targets at least 44px on touch.
- Contrast: body text and secondary text at least 4.5:1, borders at least 3:1 against their
  background.

## Keep these — they work

- The Map / Columns & Filters segmented switcher and `switchTab()`.
- The floating dock with the live row count and the two export actions.
- No Tailwind and no CSS framework: plain CSS with custom properties.
- The native shell work: edge-to-edge, transparent system bars, inset injection via
  `--inset-top` / `--inset-bottom`, and `Theme.BimKml` with DayNight.
- Every DOM id. The JavaScript looks them up by id, so only classes may change.
- All logic: XLSX parsing, KML generation, filters, box/lasso selection,
  `AndroidBridge.saveFile`, the Leaflet setup.

## Do not

- Do not change JavaScript logic, only markup and CSS.
- Do not add dependencies. No npm, no new CDN. Leaflet and SheetJS stay as they are.
- Do not add a second accent colour, gradients on text, or glows.
- Do not use `backdrop-filter`, `filter: blur()`, or animated background elements.

## Acceptance criteria — check every one before reporting done

1. `grep -c "backdrop-filter" index.html` -> 0
2. `grep -c "blur(" index.html` -> 0
3. `grep -c "@keyframes drift" index.html` -> 0
4. `grep -c "blob" index.html` -> 0
5. `grep -c -- "--accent-2" index.html` -> 0, and exactly one accent token remains
6. The default theme (no `prefers-color-scheme` override) is LIGHT
7. The only animations left are state transitions — no looping decorative animation
8. Preview table header and cells sit on an opaque background
9. Every id listed in `AGENTS.md` still exists in the file
10. No text uses opacity below 0.75

## Verify by looking, not by reading the diff

- Screenshot at 412x915 (phone) and 900x1180 (tablet), light and dark.
- Click `#loadSampleBtn` and confirm: 4 points plotted, badge reads "4 rows loaded", preview shows
  4 rows, 6 column rows, the segmented switcher switches views, the filter sheet opens, Select All
  applies and the sheet closes.
- Zero console errors.
- Measure that the dock does not cover the export buttons: the bottom edge of the export button
  must be above the top edge of the dock.
- Ship as a PR with before/after screenshots. Do not merge or tag without asking.
