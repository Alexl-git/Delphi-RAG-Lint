# DECISION 2026-12-01 -- G77 S5: the chart viewer stays WebView2; no Skia work now

Status: decided by the owner (PLAN-162 Q162-9, answer A). Revisit around 1.68.

## Decision

No Skia renderer work (revisit ~1.68); the WebView2 host `drag-lint-view.exe` (shipped 1.60, hardened 1.61)
stays the IDE chart panel.

## Why (numbers, measured 2026-12-01 on the 1.62 lane build, dot 16.1 win64)

The wait the owner sees on a chart is not the viewer. It is Graphviz starting up:

| what | Win32 font map (before) | fontconfig cache (1.62) |
|---|---|---|
| `dot -Tsvg`, two-node graph, machine at 100 % CPU | 24-64 s per run; 12.2 s of a 13.4 s run between plugin load and the first resolved font | - |
| `dot`, three real chart texts, machine at rest | 1.6-2.2 s per run | 0.24-0.50 s (first run builds the cache, ~2 s) |
| `drag-lint ask butterfly` on the site fixture | 3.3-3.6 s | 0.34-0.98 s |
| `drag-lint site` on the site fixture (13 charts) | 3.8-7.9 s | 1.3-2.1 s |
| SVG and `-Tplain` bytes | reference | identical (whole site tree identical, 14 files) |

A Skia renderer would replace the viewer, where no cost has been measured or reported, and keep the part that is
slow (dot.exe lays out every chart either way). The fix that pays is the font cache
(`DRagLint.Charts.Dot.UseDotFontCache`, lane G77S5), which needs no new runtime.

## What would reopen it

* The WebView2 Runtime becoming unavailable on supported Windows versions, or the owner asking for charts in
  a place WebView2 cannot reach.
* A measured viewer-side cost (page load, pan / zoom) above ~1 s on the owner's machine.

## Not decided here

* Panel polish from the IDE test: the owner's 1.60 / 1.61 chart cards (T160-CH1..CH5, T160-SF3, T161-CHDOCK,
  Q161-11) had no results recorded on 2026-12-01, so S5 changed no panel behaviour; the cards stay on the page.
* REV-GAP H1 (dot runs with no timeout) and V1 / V2 (viewer navigation hardening) belong to 1.63 (REV-MISC).
