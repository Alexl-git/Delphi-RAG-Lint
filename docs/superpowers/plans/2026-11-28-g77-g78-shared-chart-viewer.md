# Plan -- G-77 / G-78 shared chart viewer, one slice per release

Spec: `docs/superpowers/specs/2026-11-28-g77-g78-shared-chart-viewer-design.md`. Owner: ENGINE.
Rule: every release ships exactly one slice; each slice is shippable on its own and adds no
re-parse (no extractor change, `DRAGLINT_EXTRACTOR_VERSION` untouched). Each slice that adds or
changes a CLI surface updates `--help`, README, AI-USAGE and its featuregen entry in the same change.
Slices after S0 assume the owner answers of spec section 8 as recommended; a different answer is
re-planned before that slice starts.

## S0 -- 1.57: spike + spec (this slice)

* Spike `G77Spike.dpr` (throwaway, not merged), spec, this plan. Branch `lane/v157-g77`.
* Acceptance: spec section 4 measurements recorded from two clean runs; owner questions listed.

## S1 -- 1.58: viewer v1 in the bundle (engine only, no IDE change)

Status 2026-11-29 (lane v158-g77s1): items 1-4 done, plus the section 9 rulings that land in S1 (tab strip,
resize with the host, <= 2:1); decisions in spec section 10. Tests: `run_v158_viewer.ps1` (static),
`run_v158_viewer_driver.ps1` (WebView2 host), `tests\charts` ChartsTests.Viewer + CoreDot aspect cases.
Open for the owner: the largest ORM3 chart to measure (QUESTIONS.md OWNER-1); measured instead on the biggest
`architecture` (drag-lint, 330 KB): load 286 ms, 60 frames avg 31.3 / worst 31.4 ms.

1. Move the viewer script out of `HTML_TEMPLATE` (`src\charts\DRagLint.Charts.Ask.pas:344`) into one
   versioned source (`viewer.js` + `viewer.css` resources, still inlined into `index.html` so a bundle
   stays one offline folder). Add back / forward buttons (browser history) and a recentre action.
2. Host bridge v1 (spec 3.2): `ready`, `open`, `recentre`; `draglint://` unchanged without a host.
3. `meta.json`: `"viewer": 1` + `nodes[]` (id, qname, file, line, recentre).
4. Promote the spike into a test driver `tests\autotest\webview-driver\` (Win64, private scratch,
   15-min timeout) and a battery runner.
5. (ruling Q5 + spec 3.4) tab strip in the page fed by the host; the page fills its host and re-fits on resize;
   large layouts <= 2:1 in the shared `DotLayout`.

Acceptance (failing first, then green):
* driver on a fresh `ask butterfly` bundle: `ready` arrives; synthetic row click yields exactly one
  `open` message with the row's file + line (positive control: an old bundle yields the intercepted
  `draglint://` instead, and a bundle with the bridge removed yields neither -> test fails);
* recentre on a node yields `recentre` with that node's qname; `meta.json` `nodes[]` count equals the
  SVG link count;
* the largest real ORM3 chart (owner names it; else biggest `architecture`) loads in under 2 s and
  60 pan / zoom frames have worst frame under 50 ms on the build box -- record the numbers;
* `compare` still reads a pre-S1 saved report (existing guard green); docs-sync + registry guards green.

## S2 -- 1.59: IDE chart panel (G-78)

1. `drag-lint-view.exe` (Win64 VCL, `TEdgeBrowser`): `--parent-hwnd`, `--parent-pid`, `--bundle <dir>`;
   `WebView2Loader.dll` x64 beside it; `UserDataFolder` under `%LOCALAPPDATA%\drag-lint\`; host rules
   of spec 3.3.
2. Plugin: a dockable "drag-lint Chart" frame reusing the `GraphWindow` launch / job-object / poll code;
   `ask` results from the plugin open in it instead of the browser.
3. `open` -> IDE jumps to file:line (existing open path); `recentre` -> host runs `ask <question>
   --target <qname>` with the panel's DB and navigates; back / forward = WebView2 history.
4. No WebView2 runtime -> message in the frame + open `index.html` in the default browser.
5. Installer + `stage-engine.ps1`: ship host exe + loader; featuregen entry with full `ide-menu:` path.

Acceptance:
* driver test in host mode: embed, load, click -> `open`, recentre -> new bundle, back, forward
  (the spike sequence) passes against the built `drag-lint-view.exe`;
* runtime-missing test (env var forces the fallback) opens the browser path, exit code 0;
* plugin build Win32 + Win64 clean, lint-clean on changed units;
* owner IDE test page (click-level): open panel, click a row -> editor at the line, recentre, back,
  forward, resize, close IDE -> no orphan `drag-lint-view.exe`.

## S3 -- 1.60: API reference site MVP (G-77)

1. Verb `drag-lint site --db <db> --out <dir> [--project <x.dproj>] [--max-pages N]`: hub page (unit /
   class tree + JSON search index), one page per unit and per class / interface with DocInsight XMLDoc
   and members, one embedded chart per page (deps / class-diagram / butterfly) using viewer v1.
2. Recentre = link to the sibling page; `open` without a host = `draglint://`.

Acceptance:
* site for the drag-lint project DB: page count = indexed units + classes / interfaces (from `sql`),
  link checker reports 0 dead internal links, every page opens offline;
* a symbol with `<exception cref>` and `<remarks>` renders both (positive control: one without);
* run twice on an unchanged DB -> byte-identical output (deterministic);
* `--help`, README, AI-USAGE, featuregen entry + wiki page; docs-sync + registry guards green.

## S4 -- 1.61: site depth

* Per-symbol callers, impact, DFM wiring, tables touched; collaboration (has-a) chart; incremental
  regeneration (only pages whose symbols changed since the last run).
* Acceptance: incremental run after one edited unit rewrites only that unit's pages and their direct
  neighbours (count asserted); facts on a sample page equal `find-callers` / `impact` output.

## S5 -- 1.62: consolidation

* Owner decision on the Skia viewer (keep / retire), panel polish from the IDE test, site sample of
  drag-lint itself handed to WEBSITE for publication.
* Acceptance: owner sign-off on the S2 IDE test results; no open S1-S4 tails.
* Decided 2026-12-01 (Q162-9 A): no Skia work (revisit ~1.68); WebView2 stays -- docs\DECISION-2026-12-01-g77-s5-viewer.md.
