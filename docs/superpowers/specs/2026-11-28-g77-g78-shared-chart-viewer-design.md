# G-77 / G-78 -- one shared chart viewer (IDE panel + API reference site)

Status: design, slice 1.57 (spike + spec). Owner: ENGINE (owns Charts since 2026-11-22).
Source rows: `docs/superpowers/plans/2026-11-23-gap-wave-154-156.md` G-77, G-78, Q12, section 11.
Plan: `docs/superpowers/plans/2026-11-28-g77-g78-shared-chart-viewer.md`.

## 1. What the owner asked for

* G-78: an interactive chart panel in the IDE with pan, zoom, back, forward and recentre.
* G-77: an API reference site (GO 2026-11-23) with the same pan / zoom / navigation.
* ONE shared chart viewer serves both. Long job, sliced: one shippable slice per release.

## 2. What exists today (read from the index, 2026-11-28)

* Chart bundles: `drag-lint ask <question>` writes `graph.svg` (rows are `draglint://open?file=..&line=..`
  links), `graph.dot`, `graph.plain`, `index.html`, `meta.json`, `xref.txt`.
* `index.html` already has pan / zoom (wheel at cursor, drag, Fit, 100%, +, -, key 0), plain inline
  script, offline. Its template is the const `DRagLint.Charts.Ask.HTML_TEMPLATE`
  (`src\charts\DRagLint.Charts.Ask.pas:344`, "DOC-R1: the click is NEVER cancelled").
  No back / forward / recentre.
* IDE: `src\delphi-plugin\DragLint.Plugin.GraphWindow.pas` docks the out-of-process Skia viewer
  `drag_lint_graph.exe` (DL-Graph repo) by `--parent-hwnd` + `--parent-pid`, kill-on-close job
  object, `FindWindowEx` poll, `MoveWindow` on resize. It does not show `ask` bundles.
* Click-to-IDE: the `draglint://` protocol handler (`drag-lint-open.exe`). Live IDE click never tested.
* G-77 background: `docs\INBOX-doxypas-api-docsite.md` (DoxyPas vs our own HTML; option 3 = own HTML).

## 3. Decision: the viewer is HTML/SVG + one script; hosts are thin

The site needs HTML, so the shared viewer is the existing `index.html` script grown into a versioned
viewer. The IDE hosts it in WebView2 (Edge Chromium) inside a small out-of-process host exe that the
plugin docks exactly like `drag_lint_graph.exe` today. The Skia viewer is not merged or changed.

```
engine (ask / site)  --writes-->  bundle folder (svg + plain + meta.json + index.html/viewer.js)
                                       |                                  |
                     IDE: drag-lint-view.exe (WebView2, Win64)   site: any browser (static files)
                     docked by GraphWindow pattern                 history = browser history
                     history = WebView2 history                    recentre = link to sibling page
                     recentre = host runs `ask` again              open = draglint:// or source page
                     open = host -> IDE (protocol / IPC)
```

### 3.1 Data contract (bundle v1, additive)

* Unchanged files: `graph.svg`, `graph.plain`, `graph.dot`, `meta.json`, `index.html`.
* `meta.json` gains `"viewer": 1` and `"nodes": [{"id","qname","file","line","recentre":{"question","target"}}]`
  so recentre does not have to be parsed out of SVG titles. Old bundles (no `viewer` key) still open;
  they just have no recentre.
* `compare` keeps reading old saved reports (owner constraint, handoff 2026-11-22).

### 3.2 Host bridge (page <-> host), one async channel

* Page detects a host by `window.chrome && window.chrome.webview`.
* Page -> host (`postMessage`, JSON): `{v:1, kind:"ready", bundle}`, `{v:1, kind:"open", file, line}`,
  `{v:1, kind:"recentre", question, target}`, `{v:1, kind:"stats", ...}` (tests only).
* No host: unchanged behaviour (`draglint://` link, DOC-R1 stays).
* Host safety net: `NavigationStarting` with a `draglint:` URI is cancelled and handled by the host, so
  an OLD bundle also works in the panel with no script change (proved in the spike).
* Back / forward = the browser's own history in both hosts (each recentre is a navigation).

### 3.3 Host rules learned in the spike (binding)

1. Never call `TEdgeBrowser.ExecuteScript(js, proc)` (the callback overload) from inside a WebView2 event
   handler or from inside another script callback: it pumps a nested message loop and the callback never
   arrives (hung twice, 45 s timeout). Defer with `TThread.ForceQueue`, use the fire-and-forget overload,
   and return results through `postMessage`.
2. A cancelled navigation still raises `NavigationCompleted` (IsSuccess=False, status 14): ignore it.
3. `WebView2Loader.dll` must ship beside the host exe. On this machine it loaded only because the Windows
   Performance Toolkit is on PATH; Studio 37 does not ship it. Take it from the NuGet package
   `Microsoft.Web.WebView2` (spike used 1.0.2903.40, x64 165,968 bytes).
4. Set `UserDataFolder` explicitly under `%LOCALAPPDATA%\drag-lint\` (never next to the exe).

### 3.4 Owner layout rules (2026-11-28, binding)

1. RESIZE WITH THE HOST. The viewer fills its host (IDE panel, form, browser window) and follows every resize:
   the WebView is aligned alClient (or the host sets its bounds on every WM_SIZE), the page uses
   width/height 100% and the SVG keeps a viewBox with preserveAspectRatio="xMidYMid meet", so a resize
   re-fits the chart without a reload. The spike window did not do this (fixed size); S1 and S2 must.
   Acceptance: drag the host edge -- the chart re-fits within one frame; no scrollbars at fit-to-window zoom.
2. ASPECT RATIO <= 2:1. A large layout (architecture, butterfly, call graph) is arranged so that its
   width is at most 2x its height (2 px wide per 1 px high), not one long row: wrap wide layers into
   several rows / columns, or switch rank direction (left-right vs top-down) to the one closer to 2:1.
   Acceptance: on the largest ORM3 architecture chart and the 330 KB spike chart, bounding box
   width/height <= 2.0 (measured from the SVG viewBox), and every label still readable at fit zoom.

## 4. Spike (1.57) -- what was measured

Throwaway code: `C:\TEMP\claude\lanes\v157\G77\spike\G77Spike.dpr` (not merged). A Win64 VCL host form
stands in for the IDE dock frame and launches the same exe with `--child <panel HWND>`; the child is a
borderless form with `ParentWindow` = that HWND and a `TEdgeBrowser`. It loads two real engine bundles
made by the 1.56.0-alpha engine (private copy) from the drag-lint project DB:
A = `ask architecture --target drag-lint` (558 units, 31 back-edges; svg 329,730 bytes, 34 node groups,
224 edges, 145 links), B = `ask butterfly --target ResolveEnumValueRead` (svg 31,342 bytes, 24 links).

Two clean runs (run3, run4), times from child start:

| step | run3 | run4 |
|---|---|---|
| cross-process embed (`GetParent = panel`) | yes | yes |
| WebView2 environment + controller created | 497 ms | 435 ms |
| bundle A loaded (`NavigationCompleted`) | +313 ms | +307 ms |
| 60 rAF frames of pan + zoom on A: avg / worst | 31.2 / 31.3 ms | 31.2 / 31.4 ms |
| synthetic click on a `draglint://` row -> intercepted + cancelled in host | 12 ms | 12 ms |
| `postMessage` page -> host round trip | 11 ms | 11 ms |
| recentre (navigate to B) | 40 ms | 33 ms |
| back -> A, forward -> B (WebView2 history) | 77 / 22 ms | 52 / 20 ms |

Proved: the riskiest assumption -- an Edge viewer embedded across a process boundary into a dock HWND,
showing today's bundles unchanged, with click interception, a message channel and history -- holds.
Load and navigation are well under a second.

Not proved (carried as acceptance tests): frame time is a flat ~32 Hz for both a 330 KB and a 31 KB SVG,
so it is pacing-limited, not render-limited -- the largest ORM3 chart was NOT measured; the host was a
test form, not `bds.exe` (focus, keyboard, DPI and IDE theme untested); the live click into the IDE.

## 5. Site (G-77) shape

* New verb `drag-lint site --db <db> --out <dir>` (name to confirm): static files only, no server.
* Hub page: unit / class tree + client-side search over a generated JSON index.
* One page per unit and per class/interface: DocInsight XMLDoc (summary, params, returns, exceptions,
  remarks), members, and one embedded chart bundle (butterfly for routines, class-diagram / hierarchy
  for types, deps for units). Recentre = link to the sibling page; back / forward = browser history.
* Per-symbol facts only we have: callers, impact, DFM wiring, tables touched (later slice).
* Layout stays Graphviz in the engine (deterministic, same as `ask`); no JS layout library.

## 6. Non-goals

* No change to `drag_lint_graph.exe` or its graph-explorer mode.
* No WebView2 inside `bds.exe`; no Win32 host.
* No hosted service; the site is files the user publishes.

## 7. Risks

| risk | mitigation |
|---|---|
| WebView2 runtime missing (Server / LTSC) | host detects it and falls back to opening `index.html` in the default browser |
| huge charts stall the panel | S1 acceptance measures the largest ORM3 chart; cap + "open full chart" link |
| site size on big projects (one chart per page) | cap pages per run, incremental regeneration slice |
| bridge drift between engine and host | message `v` field; host ignores unknown kinds; driver test pins it |

## 8. Open questions for the owner (each with a recommendation)

1. IDE host: out-of-process `drag-lint-view.exe` (Win64) docked like the Skia viewer, or `TEdgeBrowser`
   inside `bds.exe`? **Recommend out-of-process**: crash isolation, one loader architecture (x64), same
   proven docking code; the spike embedded it cross-process without trouble.
2. Ship Microsoft's `WebView2Loader.dll` (NuGet `Microsoft.Web.WebView2`, redistributable) in the installer?
   **Recommend yes, x64 only, beside the host exe**; never rely on PATH.
3. No WebView2 runtime on the machine: bundle the Evergreen bootstrapper or fall back to the browser?
   **Recommend fallback to the default browser**, no bootstrapper.
4. Skia `drag_lint_graph.exe`: keep, or retire once the WebView2 panel ships? **Recommend keep untouched
   until the panel has had your IDE test, then decide**; no code merge either way.
5. Site recentre: one pre-generated chart per symbol page (bigger output) or a client-side subgraph from
   JSON (needs a JS layout library)? **Recommend pre-generated per page** (Graphviz, deterministic).
6. Site route: our own HTML from the index, or DoxyPas over the sources (parked INBOX option 1)?
   **Recommend our own HTML** -- callers / impact / wiring and the shared viewer exist only on our side.
7. The 2026-11-23 ruling targets G-77 for 1.57; sliced, the site MVP lands in 1.60 and the panel in 1.59.
   Accept that order? **Recommend yes: panel first** (reuses every bundle `ask` already writes).
8. Verb name for the site generator: `site`, `docs-site` or `api-site`? **Recommend `site`**.

## 9. Owner rulings (live, 2026-11-28 ~20:00)

- Q1 A: separate program drag-lint-view.exe (64-bit) docked into the IDE.
- Q2/Q3 A: ship 64-bit WebView2Loader.dll beside the host exe (never via PATH); no runtime -> default browser; no bootstrapper.
- Q4 A: Skia viewer kept untouched until the owner has IDE-tested the new panel.
- Q5: TABS -- one viewer process shows every opened chart as a tab (tab strip in the viewer page, so the IDE panel and the site share it); never one program per chart. Slice S1 (1.58), ~0.5 day. Site pages stay pre-generated per page.
- Q6 A: our own HTML from the index.
- Q7 A: panel first (1.59), site MVP 1.60. Owner asked the 1.60 ETA: ~2026-12-07 (Dec 5-10).
- Q8 A: verb name `site`.
- Layout rules 3.4 (resize with host, <= 2:1) are binding.
