# Features

Code intelligence for Delphi: explains, checks, documents and refactors your projects.
It explains, checks, documents and refactors, and it is also a 2-way [field repository](field-repository) for database fields, forms and Delphi units.

Everything drag-lint does, grouped. Counts on this page were taken from the
running build (`drag-lint rules --json`), not written by hand.

Three surfaces expose these: the **CLI** (`drag-lint <verb>`), the **RAD Studio
plugin** (see [IDE Menu Reference](IDE-Menu-Reference)), and the **language
server** (`drag-lint lsp`).

Inside the plugin, not everything lives on the main menu. **Auto-fix and
"allow this finding" are reachable only by right-clicking a node in the
Structure form** -- see [Fix it](Fix-it), [Fix all in unit](Fix-all-in-unit),
[Fix all in project](Fix-all-in-project) and
[Allow this message](Allow-this-message). There is also a Project Manager
right-click item, [drag-lint: Project Rules...](drag-lint-Project-Rules).

## Notes carried over from the hand-written page

These were prose on the hand-written Features page and have no registry field. Each belongs on the page that owns its topic; move it there and delete it here.

### Linting

**Newest -- the coupling rules.** `global-only-uses-edge` (a global variable is
the only reason unit A depends on unit B, so relocating it deletes the `uses`
edge), `uses-global-census` (how heavy that edge is), `duplicate-global-decl`
(the same interface-level name in two units, so `uses` order decides which one
compiles), `with-hides-outer-symbol` and `stat-gated-destructive`. The first
three are `project-wide` and therefore only reachable through `lint-all` --
`lint <path>` is a genuine subset and never runs them.

Formatting: drag-lint drives **YADF** (the Delphi formatter) for the current
unit or the whole active project, straight from the IDE menu -- see
[Format with YADF](Format-with-YADF) and
[Format Whole Project with YADF](Format-Whole-Project-with-YADF).
**Formatting does not invalidate suppressions.** A `dl:ok` hash is computed over
a normalised line -- whitespace stripped, identifiers lowercased -- so
reindenting and re-spacing cannot change it. Verified on a real file: 10 markers
in, 10 markers out, whitespace the only difference.

Suppression:

* `// drag-lint:ignore [rule-id ...]` -- silence a line.
* `// dl:ok <rule-id>@<hash> -- reason` -- a **reviewed marker**: it carries a
  hash of the line's code tokens and **re-reports itself if the code changes**,
  so a review cannot outlive the code it reviewed. Reindentation and case
  changes do not invalidate it.
* `REVIEWED <yyyy-mm-dd>` anywhere in a marker's reason records when a human last
  re-read it (`-- REVIEWED 2026-09-23 the loop is bounded`). It is a comment, so it
  never changes the hash. `review-marker-reason-unreviewed` (OFF by default)
  reports a missing, invalid, future or too-old stamp (`max_age_days`, default 180).
* `review-marker-placeholder-hash` (ON) reports a marker whose `@hash` was never
  computed (`@0000`, `@xxxx`), including an `@0000` one written in a block
  comment, where no marker is read -- it suppresses nothing.

### Diagrams and charts

Ask a formal question about one symbol and get a clickable chart back. In RAD
Studio, put the caret on the symbol and pick the question from **drag-lint >
Reports**; the chart opens in the browser and the text answer is copied as a
DocInsight `/// <remarks>` block that Auto Document leaves alone. Outside the IDE,
`charts\src\Ask-Report.ps1` asks the same questions. Twenty-five questions: `round-trip`, `butterfly`,
`who-calls`, `what-it-calls`, `who-writes`, `who-reads`, `change-impact`,
`tested-by`, `effects`, `touches-tables`, `class-surface`, `hierarchy`, `deps`,
`cycles`, `wiring`, `lifecycle`, `event-wiring`, `architecture`,
`protocol-trace`, `crosses-boundary`, `shown-where`, `exception-paths`,
`consumers`, `feeds-from` and `lands-where`. Every row in a chart is a fact with a file and a line, and links
back to it.

---

## Indexing

Build and maintain the per-project and library indexes.

| Feature | Surfaces | Status |
|---|---|---|
| [Auto-Document Whole Project](Auto-Document-Whole-Project) | drag-lint > Generate & Export > Auto-Document Whole Project... |  |
| [Conditional symbols of a library index (--define)](index-defines) | `index` |  |
| [Conditional-define-aware indexing](conditional-index) | `index`; `hover`; `resolve-dbs`; `migrate-dbs`; `mcp get_symbol_doc`; `mcp find_symbol`; `lsp textDocument/hover`; `lsp textDocument/definition` |  |
| [Custom attributes in the index](Index-DB-Schema) | `sql` |  |
| [Include-file indexing and IF evaluation](inc-indexing) | `index` |  |
| [Index a project against its active build config](index-build-config) | `index` |  |
| [Index DB schema reference](Index-DB-Schema) | `schema`; `sql` |  |
| [Index on several extraction threads](index-workers) | `index` |  |
| [index](index) | `index` |  |
| [Library bindings for bare reads, paren-less calls and function-result receivers](library-first-resolve) | `usages`; `index` |  |
| [Library path of the project's Delphi](target-bds-library-path) | `index`; `reconcile-project` |  |
| [migrate-dbs](migrate-dbs) | `migrate-dbs`; drag-lint > Index & Maintenance > Migrate Index DBs to _D-RAG... |  |
| [Per-host bindings for refs in a shared include](inc-indexing) | `query`; `usages` |  |
| [pp-profile](pp-profile) | `pp-profile` |  |
| [Programs without a .dproj: .cfg and .dof](Old-program-options) | `index` |  |
| [purge-locals](purge-locals) | `purge-locals`; drag-lint > Index & Maintenance > Shrink Index (purge locals)... |  |
| [Rebuild Index for This Project](Rebuild-Index-for-This-Project) | drag-lint > Index & Maintenance > Rebuild Index for This Project; `index` |  |
| [Rebuild Library Index](Rebuild-Library-Index) | drag-lint > Index & Maintenance > Rebuild Library Index |  |
| [Rebuild platform libraries from scratch (index --all --fresh)](Maintenance) | `index` |  |
| [References for declaration positions](index-declaration-refs) | `index`; `usages` |  |
| [register-project](Features) | `register-project` |  |
| [Resolver fixes in 1.52](library-first-resolve) | `index` |  |
| [schema](schema) | `schema` |  |
| [Show Resolved DBs (debug)](Show-Resolved-DBs-debug) | drag-lint > Index & Maintenance > Show Resolved DBs (debug)...; `resolve-dbs` |  |
| [Source files in another code page](source-code-page) | `index`; `info` |  |
| [Stable symbol ids on an incremental index](symbol-id-reuse) | `index` |  |
| [verify-index](verify-index) | `verify-index` | internal |
| [What an index run could not read](index-not-readable) | `index` |  |

## Search and navigation

Find symbols, callers, callees, text and types in the index.

| Feature | Surfaces | Status |
|---|---|---|
| [call-path](call-path) | `call-path`; drag-lint > Uses & Dependencies > Call Path Between Two Routines... |  |
| [check-init](check-init) | drag-lint > Analyze > Check Initialization of Identifier at Cursor...; Editor: drag-lint > Check Initialization of Identifier at Cursor...; `mcp check_init`; `check-init` |  |
| [Class Surface](Class-Surface) | drag-lint > Inspect Symbol > Class Surface...; `surface` |  |
| [Compiler Hints](Compiler-Hints) | drag-lint > Code Quality > Compiler Hints...; `query hints` |  |
| [Components named in a string](component-names) | `usages`; `lint-all` |  |
| [context](context) | `context` |  |
| [exception-facts](exception-facts) | `exception-facts` |  |
| [Find Undocumented (public)](Find-Undocumented-public) | drag-lint > Code Quality > Find Undocumented (public)...; `query find` |  |
| [Find Usages](Find-Usages) | drag-lint > Find Usages...; drag-lint > Find Usages > This symbol; drag-lint > Find Usages > Project; drag-lint > Find Usages > Group; drag-lint > Find Usages > Everywhere; Editor: drag-lint > Find Usages > This symbol; Editor: drag-lint > Find Usages > Project; Editor: drag-lint > Find Usages > Group; Editor: drag-lint > Find Usages > Everywhere; `mcp find_usages` |  |
| [Find Usages](Find-Usages-context) | Structure form: Find Usages; `usages` |  |
| [find-callees](find-callees) | `find-callees`; drag-lint > Uses & Dependencies > What This Routine Calls (callees)... |  |
| [find-unit](find-unit) | `find-unit`; drag-lint > Uses & Dependencies > Find Unit for Symbol (add to uses)... |  |
| [flow](flow) | `flow` |  |
| [Gain (counted savings)](Gain-usage-log) | `gain` |  |
| [Go to Declaration](Go-to-Declaration) | Structure form: Go to Declaration |  |
| [Go to Definition](Go-to-Definition) | drag-lint > Go to Definition |  |
| [Go to Implementation](Go-to-Implementation) | Structure form: Go to Implementation |  |
| [happens-before](happens-before) | `happens-before` |  |
| [helpers-of](helpers-of) | `helpers-of`; drag-lint > Refactor > Helpers of Type... |  |
| [Hover at Cursor](Hover-at-Cursor) | drag-lint > Hover at Cursor; `hover` |  |
| [outline](outline) | `outline`; drag-lint > Show Structure |  |
| [query --concept: captions, places and field links](caption-concepts) | `query` |  |
| [query --concept](concept-search) | `query` |  |
| [query --kind --all](query-kind-all) | `query` |  |
| [query --name-like](query-name-like) | `query` |  |
| [query --scm and --pattern](query-scm) | `query` |  |
| [query --text --near](query-text-near) | `query` |  |
| [query ancestors](query-ancestors) | `query ancestors`; drag-lint > Inspect Symbol > Ancestors of Type (full chain)... |  |
| [query border-links](query-border-links) | `query border-links`; `mcp border_links` |  |
| [query descendants](query-descendants) | `query descendants`; drag-lint > Inspect Symbol > Descendants of Class... |  |
| [query find-callers](query-find-callers) | `query find-callers`; drag-lint > Find Usages... |  |
| [query regions](query-regions) | `query regions` |  |
| [query type-usage](query-type-usage) | `query type-usage` |  |
| [query typecat](query-typecat) | `query typecat` |  |
| [query unit-usage](query-unit-usage) | `query unit-usage` |  |
| [query](query) | `query` |  |
| [Show Completion](Show-Completion) | drag-lint > Show Completion |  |
| [Show Signature Help](Show-Signature-Help) | drag-lint > Show Signature Help |  |
| [Show Structure](Show-Structure) | drag-lint > Show Structure |  |
| [Symbol Search](Symbol-Search) | drag-lint > Symbol Search...; `query` |  |
| [Symbol Slice](Symbol-Slice) | drag-lint > Inspect Symbol > Symbol Slice...; `slice` |  |
| [syntax-count](syntax-count) | `syntax-count` |  |
| [Type at Cursor](Type-at-Cursor) | drag-lint > Inspect Symbol > Type at Cursor; `typeat` |  |
| [usages](usages) | `usages`; drag-lint > Find Usages... |  |
| [uses-recover](uses-recover) | `uses-recover` |  |
| [wiki](wiki) | `wiki` |  |

## Linting

Rules, autofix, suppression markers and project-wide checks.

**901 rules. 168 have an auto-fix. 434 are on by default.** 739 are built-in checks; 157 are external tree-sitter `.scm` rules you can read and extend in `rules\`; 5 are samples of [your own queries on the index](own-rules). Run `drag-lint rules` for the always-current catalogue.

| Category | Rules | With auto-fix |
|---|---:|---:|
| bug-patterns | 327 | 48 |
| complexity | 19 | 3 |
| concurrency | 10 | - |
| data-flow | 16 | 3 |
| dead-code | 29 | 16 |
| dependency-injection | 13 | - |
| documentation | 12 | 6 |
| field-repo | 19 | - |
| firedac | 8 | 3 |
| metrics | 8 | - |
| modernize | 14 | 10 |
| naming | 16 | 10 |
| other | 22 | 4 |
| platform | 20 | 4 |
| policy | 8 | - |
| project-wide | 86 | 9 |
| refactoring | 47 | 20 |
| resource-lifetime | 31 | 9 |
| review-markers | 6 | 2 |
| security | 78 | 2 |
| structure | 43 | 18 |
| ui | 1 | 1 |
| visual | 68 | - |
| **Total** | **901** | **168** |

| Feature | Surfaces | Status |
|---|---|---|
| [Ancestor not in project (lint rule)](ancestor-not-in-project) | `lint-all` |  |
| [Application-level lint rules](application-level-rules) | `lint-all`; `lint`; `lint-all` |  |
| [Array index possibly out of range lint rule (index-possibly-out-of-range)](index-possibly-out-of-range) | `lint` |  |
| [Autofix for fixable rules](autofix-wave) | `lint` |  |
| [Bare re-raise and Equals overload lint rules (both OFF)](reraise-and-equals-rules) | `lint` |  |
| [Blocking wait behind a form event lint rule (OFF)](ui-handler-reaches-blocking-wait) | `lint-all` |  |
| [Bug-shape rules: comparisons and calculations that cannot mean what they say](bug-shape-rules) | `lint`; `lint-all` |  |
| [Captions, shortcuts, dialogs and messages by the UI guidelines (eleven rules)](ui-wording-layout) | `lint-all` |  |
| [CLI fixes in 1.51.1](v1511-cli-fixes) | `lint-all`; `rules`; `info`; `index`; `find-deadcode` |  |
| [Colours for light and dark (rules)](visual-colours) | `lint-all` |  |
| [Complexity counts the if-expression](complexity-if-expression) | `lint-all` |  |
| [Compliance labels (CWE, CERT, MISRA)](compliance-labels) | `rules`; `lint-all` |  |
| [Component-authoring lint rules](component-authoring-rules) | `lint`; `lint-all` |  |
| [Connection and input security rules](v210-connection-and-input-security) | `lint-all`; `lint` |  |
| [const-string-param-mutated: const string parameter mutated in place](v169-const-string-param-mutated) | `lint` |  |
| [Constructor order, callbacks, dataset loops and small shapes: six rules (OFF)](proof-rules) | `lint-all`; `lint` |  |
| [Controls that overlap (three rules)](visual-overlap) | `lint-all` |  |
| [Controls that reach outside their parent (rules)](visual-outside) | `lint-all` |  |
| [Copy All Diagnostics](Copy-All-Diagnostics) | Structure form: Copy All Diagnostics |  |
| [Copy Diagnostics (Current File)](Copy-Diagnostics-Current-File) | About window: Copy Diagnostics (Current File); `lint` |  |
| [Copy Selected Diagnostics](Copy-Selected-Diagnostics) | Structure form: Copy |  |
| [Counts and borders: five rules](off-by-one-rules) | `lint-all`; `lint` |  |
| [Credentials in URLs, logs and errors; SQL macro text](v200-credential-rules) | `lint-all`; `lint` |  |
| [Crypto and web Sonar rules: weak hash, seeded RNG, short keys, IV, routes](v170-sonar-crypto) | `lint-all`; `lint` |  |
| [Cycle edge written in an include (lint rule)](cycle-edge-in-include) | `lint-all`; `lint` |  |
| [Data clump (lint rule)](smell-rules-and-repair-time) | `lint-all` |  |
| [Data module reaching a global form (lint rule)](datamodule-form-global) | `lint-all` |  |
| [Data-flow rules that know a parameter's mode](flow-out-arg-rules) | `lint-all` |  |
| [Data-module rules](datamodule-rules) | `lint-all`; `lint-all`; `lint-all`; `lint-all` |  |
| [Data-shape rules: records, dictionary keys, guards and exceptions](data-shape-rules) | `lint`; `lint-all` |  |
| [Data-sized allocations, open kernel objects, unchecked privileged actions](v200-access-rules) | `lint`; `lint-all` |  |
| [Dataset and transaction lint rules](dataset-rules-v151) | `lint` |  |
| [Deadlock with the main thread lint rule (OFF)](main-thread-deadlock) | `lint-all` |  |
| [debug-display-placeholder + attribute-aware member-could-be-private](v152-attrrules) | `lint` |  |
| [Declaration-section tidy-ups with a gated --fix](v167-rc-f3) | `lint`; `lint`; `lint`; `lint`; `lint` |  |
| [Default-on form, dataset and data-module rules](rule-defaults-152) | `lint`; `rules` |  |
| [Desktop taint source profile](v240-taint-desktop-profile) | `lint-all`; `lint` |  |
| [Disable rule (this line, this unit, this project)](v152-disable-rule) | `rules disable`; `rules enable`; `rules`; drag-lint > Code Quality > Disable Rule...; Editor: drag-lint > Disable Rule... |  |
| [Downgrade fixes (compat rules)](compat-downgrade-fixes) | `lint` | planned |
| [drag-lint: Project Rules](drag-lint-Project-Rules) | Project Manager: drag-lint: Project Rules; `rules` |  |
| [Dropped results of value-returning RTL functions (OFF)](rtl-result-discarded) | `lint` |  |
| [Effect-free call in a loop that could move out (lint rule)](effect-free-in-loop-invariant) | `lint-all` |  |
| [Encoding, parameter-name and inherited-call rules](v168-sca-gap-rules) | `lint`; `lint`; `lint`; `lint`; `lint` |  |
| [Estimated repair time (lint-all line)](smell-rules-and-repair-time) | `lint-all` |  |
| [Exception and inherited lint rules](exception-and-inherited-rules) | `lint`; `lint-all` |  |
| [exceptions-sync](Features) | `exceptions-sync` |  |
| [explain](explain) | `explain` |  |
| [Fast one-file lint on a large index](one-file-lint-speed) | `lint` |  |
| [Faster lint-all project phase](lint-all-project-phase-speed) | `lint-all` |  |
| [Field repository DFM lint rules (repo-size-drift and five more)](repo-lint-rules) | `lint-all`; `lint-all` |  |
| [Field repository lookup lint rules (keyfields drift, dataset missing)](repo-lint-rules) | `lint-all`; `lint-all` |  |
| [Field written but never read (lint rule)](field-written-never-read) | `lint-all` |  |
| [Files under a lock or in frequent events, old names in comments (three rules)](fact-rules) | `lint-all`; `lint` |  |
| [Finalization reaching a unit already finalized (lint rule)](finalization-after-dependency) | `lint-all` |  |
| [Fix all in project](Fix-all-in-project) | Structure form: Fix all in project |  |
| [Fix all in unit](Fix-all-in-unit) | Structure form: Fix all in unit; `lint` |  |
| [Fix all reliability (1.31.3)](Fix-all-reliability) | Structure form: Fix all in unit; `lint` |  |
| [Fix it](Fix-it) | Structure form: Fix it; `lint`; `uses-fix` |  |
| [Fix tiers: certain, possible, suggestion](autofix-tiers) | `lint-all`; `lint-all`; `lint`; `rules` |  |
| [Fixed-array counter unchecked lint rule (fixed-array-counter-unchecked)](fixed-array-counter-unchecked) | `lint` |  |
| [Fonts of Windows 11 and Office, and font files in the setup (OFF)](font-rules) | `lint-all`; `lint` |  |
| [Fonts too small to read or not on this PC (four rules)](font-sizes) | `lint-all` |  |
| [Forgotten events, incomplete Assign, replaced objects: five rules](class-contract-rules) | `lint-all` |  |
| [Form and unit consistency rules](form-unit-consistency-rules) | `lint`; `lint-all` |  |
| [Form Check](form-check) | drag-lint > Form Check > This form; drag-lint > Form Check > All forms of the project; `form-check` |  |
| [Form files that fail to load (lint rules)](dfm-load-rules) | `lint-all` |  |
| [Form rules in one category: visual](visual-rules) | `rules` |  |
| [Form-file data-binding rules](v151-dfm-binding-rules) | `lint` |  |
| [Format Whole Project with YADF](Format-Whole-Project-with-YADF) | drag-lint > Format Whole Project with YADF...; `format`; `index` |  |
| [Format with YADF](Format-with-YADF) | drag-lint > Format with YADF; `format` |  |
| [Forms that Delphi multiplies when it loads them](visual-scaled-at-load) | `lint-all` |  |
| [Four PRO-GAPS rules: suffixes, inline types, bitwise not, cast before Free](v167-rc-p) | `lint`; `lint`; `lint`; `lint` |  |
| [Gap-wave lint rules](gap-wave-rules) | `rules` |  |
| [Global set in initialization and never freed (lint rule)](global-set-in-initialization-never-freed) | `lint-all` |  |
| [Half-filled records, code page texts, comments in forms: six rules](own-fault-rules) | `lint-all`; `lint` |  |
| [Heavy work in an initialization section (lint rule)](heavy-initialization) | `lint-all` |  |
| [House-style profiles](house-profiles) | procedure: `docs\wiki\house-profiles.md` |  |
| [Identifier case mismatch (lint rule)](identifier-case-mismatch) | `lint-all` |  |
| [Implicit ANSI conversion and inconsistent lock rules](v169-rch1-rules) | `lint`; `lint` |  |
| [Index-backed form and call rules](v167-rc-g4) | `lint-all`; `lint`; `lint`; `lint` |  |
| [Initialization reaching a unit that initializes later (lint rule)](init-order-hazard) | `lint-all` |  |
| [Interface and object mixing across routines rule](v169-alias-mixing-rule) | `lint` |  |
| [Interfaced object set to nil (lint rule)](interfaced-object-nil-leak) | `lint-all` |  |
| [Letters, colours and fonts of a form (four rules)](visual-ideas) | `lint-all` |  |
| [lint / lint-all refresh a stale project index first (--no-reindex)](stale-index-reindex) | `lint`; `lint-all` |  |
| [Lint Buffer (Unsaved)](Lint-Buffer-Unsaved) | About window: Lint Buffer (Unsaved); `lint` |  |
| [Lint only what changed since a revision](lint-changed-since) | `lint-all` |  |
| [Lint rule for calls that never return (noreturn)](v156-noreturn-contract) | `lint` |  |
| [Lint rule for sensitive data in logs, files, lists and JSON](schema-sensitive-field-exposed) | `lint-all`; `lint` |  |
| [Lint rule nullable-read-as-value](nullable-read-as-value) | procedure: `docs\wiki\nullable-read-as-value.md` |  |
| [Lint rule schema-precision-loss and lint --repo](schema-precision-loss) | `lint-all`; `lint` |  |
| [Lint rule: form no menu or click reaches (form-no-ui-path)](form-no-ui-path) | `lint-all`; `lint-all` |  |
| [Lint rule: SQL built with Format (sql-injection-format)](sonar-security-rules) | `lint` |  |
| [Lint rule: typed text between quotes of an SQL text (typed-text-in-sql-literal)](typed-text-in-sql) | `lint` |  |
| [Lint rule: weak TLS version (weak-tls-version)](sonar-security-rules) | `lint` |  |
| [Lint rules added in 2.3: regex range, epsilon, Format, credential, cursor](lint-rules-230) | `lint` |  |
| [Lint rules for error codes, call order and lost objects](lint-rules-210) | `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint` |  |
| [Lint rules for form files: tab order, accelerators, shortcuts, actions, hints](v154-dfm-form-rules) | `lint` |  |
| [Lint rules for keys, indexes, stored handlers and generated units](repository-query-rules) | `lint-all`; `lint` |  |
| [Lint rules for repeated, impossible and misleading expressions and source text](v154-expr-rules) | `lint` |  |
| [Lint rules for results, parameters, nested addresses and overlays](v154-flow-rules) | `lint` |  |
| [Lint rules for unfreed container items and unowned instances](v156-mem-rules) | `lint`; `lint`; `lint` |  |
| [Lint rules for values the database refuses](schema-stored-values) | `lint-all`; `lint` |  |
| [Lint rules new in 1.65](lint-rules-165) | `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all` |  |
| [Lint rules new in 1.66](lint-rules-166) | `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint-all` |  |
| [Lint rules new in 1.67](lint-rules-167) | `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint` |  |
| [Lint rules on SQL joins, keys and Firebird procedures](sql-schema-rules) | `lint`; `lint-all` |  |
| [Lint rules on SQL text: NULL, INSERT, joined words, LIKE wildcard](sql-text-rules) | `lint` |  |
| [Lint rules on the static type of a reference](ref-type-rules) | `lint-all` |  |
| [Lint rules schema-unknown-column, -type-mismatch and -required-not-set](v154-schema-rules) | `lint-all` |  |
| [Lint rules sql-param-mismatch and query-in-loop](v154-sql-rules) | `lint` |  |
| [Lint rules unconnected-control, command-does-nothing and hanging-handler](v152-unconn-rules) | `lint` |  |
| [Lint rules: ambiguous uses, narrowing assignments, open abstracts, dead handlers](v156-oo-a-rules) | `lint`; `lint-all`; `lint-all`; `lint-all` |  |
| [Lint rules: class and literal hygiene (locals, literals, DUnitX, Variant loops)](v156-oob-rules) | `lint-all`; `lint`; `lint`; `lint` |  |
| [Lint rules: Single-precision Math calls and form-file smells](v156-math-dfm-rules) | `lint`; `lint` |  |
| [Lint rules](rules) | 901 rules, 168 fixable; `rules` |  |
| [lint-all in several processes (--jobs)](lint-all-jobs) | `lint-all` |  |
| [lint-all says where its time went (--timings)](lint-all-speed) | `lint-all` |  |
| [lint-all](lint-all) | `lint-all`; `lint-all` |  |
| [lint-project](lint-project) | `lint-project`; drag-lint > Code Quality > Project Structure Rules (god-class, layering...)... |  |
| [lint-tree](lint-tree) | `lint-tree` |  |
| [lint](lint) | `lint` |  |
| [Lock misuse rules](lock-misuse-rules) | `lint`; `lint-all` |  |
| [Lock order inversion rule](v156-lock-order-rule) | `lint-all` |  |
| [Lost object and local time rules](v200-lost-object-and-local-time-rules) | `lint`; `lint`; `lint` |  |
| [member-could-be-private lint rule](v152-atlb-rules) | `lint-all` |  |
| [Memory and string-pointer lint rules (PChar, raw memory, leaks, byte counts)](memory-string-pointer-rules) | `lint-all` |  |
| [metrics duplication percentage, taint-ssrf](v169-sonar-3) | `metrics`; `lint-all` |  |
| [Misread-code rules: code that does not do what it seems to do](misread-code-rules) | `lint`; `lint-all` |  |
| [Monitor on Self lint rule (OFF)](lock-on-shared-object) | `lint` |  |
| [Names, parameters, calls and directives of one unit: seven rules (OFF)](local-rules) | `lint-all`; `lint` |  |
| [New findings only (Structure form)](Structure-New-Only) | drag-lint > Show Structure |  |
| [Nil-use, property-field, bare-Free and hidden-member lint rules (all OFF)](nil-use-and-hiding-rules) | `lint` |  |
| [Object-model lint rules (Equals/hash, events, GUIDs, exports)](object-model-rules) | `lint-all` |  |
| [Old 3D borders and fonts outside your list (OFF)](old-forms) | `lint-all`; `lint` |  |
| [Opaque to analysis (lint rule)](opaque-to-analysis) | `lint-all` |  |
| [Overflow tests, floating-point counters, NaN and random ranges](v210-number-rules) | `lint` |  |
| [Override with another default value (lint rule, OFF)](override-changes-default-param) | `lint-all` |  |
| [Parameter type too wide (lint rule)](parameter-type-too-wide) | `lint-all` |  |
| [parameter-type-too-wide: the autofix](v152-ptw) | `lint-all`; `lint` |  |
| [Per-rule time budget in the rule frame (rule-skipped-budget)](rule-time-budget) | `lint`; `lint-all`; `index` |  |
| [Plain-text secrets by key name in config files and source reads](v210-secret-files) | `lint`; `lint-all` |  |
| [Portable finding fingerprints](finding-fingerprints) | `lint-all` |  |
| [Proved and uncertain data-flow findings (used-before-assignment, object-leak)](proved-flow-findings) | `lint-all` |  |
| [Read but never assigned (lint rule)](read-never-assigned) | `lint-all` |  |
| [Rename across every project that compiles a shared unit](Multi-Project-Rename) | `lint`; Structure form: Fix it; Structure form: Fix all in unit |  |
| [Rescan this unit](Rescan-this-unit) | Structure form: Rescan this unit; `index` |  |
| [Reserved words as names, implicit package imports, contract-unit globs](v152-atla-rules) | `lint`; `lint-all` |  |
| [Reset that leaves a field out (lint rule, OFF)](reset-misses-field) | `lint-all` |  |
| [Resource injection taint rule](v290-taint-resource-injection) | `lint-all` |  |
| [review-marker-remeasured hint](Review-Marker-Remeasured) | procedure: `docs\wiki\Review-Marker-Remeasured.md` |  |
| [RTL collection and environment lint rules](v151-rtl-collection-rules) | `lint`; `lint-all` |  |
| [RTL string and path lint rules](v151-rtlstr-rules) | `lint` | experimental |
| [RTTI unavailable (lint rule)](rtti-unavailable) | `lint-all` |  |
| [Rule defaults measured in 1.68](rule-defaults-168) | `rules`; `explain` |  |
| [Rules for faults the user of a form meets (fifteen rules)](ui-faults) | `lint-all` |  |
| [Rules from the UI guidelines for Windows (nineteen rules)](ui-guideline-rules) | `lint-all` |  |
| [Rules of your own](own-rules) | `rule-check`; `rule-allow`; drag-lint > Rules > New Rule from a Query... |  |
| [Run AST Checks](Run-AST-Checks) | About window: Run AST Checks; `check-ast` |  |
| [Run Diagnostics (didSave)](Run-Diagnostics-didSave) | About window: Run Diagnostics (didSave) |  |
| [Run Lint All (Full Report)](Run-Lint-All-Full-Report) | drag-lint > Code Quality > Run Lint All (Full Report)...; `lint-all` |  |
| [Run notices stay out of the findings (--notices-file)](run-notices) | `lint-all`; `lint`; `rules` |  |
| [Schema-aware lint (lint rules)](schema-lint) | `lint-all` |  |
| [SetLength uninitialised read and thread global write rules](v169-rch2-rules) | `lint`; `lint` |  |
| [Simplification and platform-call rules](simplification-rules) | `lint`; `lint-all` |  |
| [Six small rewrites with a safe --fix](v167-rc-f1) | `lint`; `lint`; `lint`; `lint`; `lint`; `lint`; `lint` |  |
| [Smell rules: replace temp with query, primitive obsession, derived variable](smell-rules-g60-and-halstead) | `lint`; `lint-all`; `lint-all` |  |
| [Speculative generality (lint rule)](smell-rules-and-repair-time) | `lint-all` |  |
| [Spring4D AST rules: resolve in loop, service locator, swallowed errors](di-container-rules) | `lint`; `lint`; `lint` |  |
| [Spring4D container rules: resolve, registration, captive and build order](di-container-rules) | `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint-all`; `lint`; `lint-all`; `lint-all` |  |
| [Stream buffer used after free (lint rule)](stream-buffer-after-free) | `lint-all` |  |
| [Style, loop and ordering rules](v151-style-loop-rules) | `lint` |  |
| [Superseded rules report one finding per site](superseded-rules) | `rules` |  |
| [Taint analysis (SQL, command, path, deserialization, HTML, log)](taint-analysis) | `lint-all` |  |
| [Taint sinks: format string, open redirect, regex injection](v167-rc-g5) | `lint-all`; `lint-all`; `lint-all` |  |
| [Target compiler (--target-compiler)](target-compiler) | `lint`; `lint-all`; `rules`; `index`; `lsp workspace/executeCommand`; drag-lint > Code Quality > Run Lint All (Full Report)... |  |
| [Text hygiene rules with a gated fix](v167-rc-f2) | `lint`; `lint`; `lint`; `lint` |  |
| [Text rules: bidi, invisible, control chars, TODO, header, strings](text-rules) | `lint-all` |  |
| [Text, message and nil-test rules: calls and tests that do nothing](text-and-nil-rules) | `lint`; `lint-all` |  |
| [Texts that do not fit their control (two rules)](visual-cut) | `lint-all` |  |
| [Third-party code in a project lint-all](v154-own-filter) | `lint-all` |  |
| [Thread lifetime lint rules (v151 THR-A)](v151-thr-a-rules) | `lint`; `lint-all` |  |
| [Thread race and blocking rules](v151-thread-race-rules) | `lint` |  |
| [Thread safety rules](thread-safety-rules) | `lint`; `lint-all` |  |
| [Threads nobody waits for](thread-not-waited-for) | `lint-all`; `lint` |  |
| [Type-level dl:ok review](Type-Level-Review-Marker) | procedure: `docs\wiki\Type-Level-Review-Marker.md` |  |
| [type-name-prefix: expected letter from the ancestor chain](Type-Name-Prefix-Origin) | `lint`; `lint-all`; `lint` |  |
| [Typed lint rules (DelphiLSP types)](typed-rules) | procedure: `docs\wiki\typed-rules.md` | experimental |
| [Typing and ownership lint rules (casts, Self as interface, destructors)](typing-and-ownership-rules) | `lint-all`; `lint` |  |
| [unit-used-by-no-unit rule; unit-not-in-dpr outside the project roots](v152-proj2) | `lint-all` |  |
| [Unquoted program path lint rule (OFF)](createprocess-unquoted-path) | `lint` |  |
| [Unused results, constant arguments, datasets saved open (three rules)](call-rules) | `lint-all`; `lint` |  |
| [unused-parameter on stubs, duplicate-global-decl wording](unused-parameter-stub-210) | `lint-all` |  |
| [User input inside a transaction lint rule](user-input-inside-transaction) | `lint-all` |  |
| [warm-rule-cache](warm-rule-cache) | `warm-rule-cache` |  |
| [Weak crypto and certificate-check taint rule](v220-taint-weak-crypto) | `lint-all` |  |
| [Web and crypto Sonar rules, secrets in config files, sent-not-handled](v169-sonar-4) | `lint`; `lint-all` |  |
| [Wider built-in rules (1.51)](v151-wid-ast-rules) | `lint` |  |
| [Wider scm rules and three new fixers](v151-wid-scm-rules) | `lint` |  |
| [Wrong use of Windows and RTL calls: seven rules](system-call-rules) | `lint-all`; `lint` |  |

## Documentation

DocInsight comments generated from the index, and drift detection.

| Feature | Surfaces | Status |
|---|---|---|
| [Bookmarks (IDE)](Bookmarks-IDE) | drag-lint > Bookmarks > List Bookmarks in This Unit...; drag-lint > Bookmarks > Go to Bookmark...; drag-lint > Bookmarks > Strip Bookmarks from This Unit...; drag-lint > Bookmarks > Restore Bookmarks... |  |
| [bookmarks](bookmarks) | `bookmarks`; `bookmarks-strip`; `bookmarks-restore` |  |
| [dl:wiki concept blocks](Wiki-Blocks-Authoring) | `wiki`; procedure: `docs\wiki\Wiki-Blocks-Authoring.md` |  |
| [Doc Comment Stub (symbol)](Doc-Comment-Stub-symbol) | drag-lint > Generate & Export > Doc Comment Stub (symbol)...; `generate-docs` |  |
| [doc-coverage](doc-coverage) | `doc-coverage` |  |
| [doc-cref-unresolved: references in doc comments that lead nowhere](doc-cref) | `lint-all` |  |
| [doc-drift](doc-drift) | `doc-drift` |  |
| [doc-engine-refresh: engine-written doc text is behind the index](doc-engine-refresh) | `lint-all` |  |
| [doc-example-does-not-compile: checked examples in doc comments](doc-examples) | `document`; `lint-all` |  |
| [doc-forget](Features) | `doc-forget`; drag-lint > Generate & Export > Forget Documentation Project Tag...; drag-lint > Generate & Export > List Documentation Project Tags |  |
| [Document it](Document-it) | Structure form: Document it; `document` |  |
| [Document project](Document-project) | Structure form: Document project; `document` |  |
| [Document unit](Document-unit) | Structure form: Document unit; `document` |  |
| [document-all](document-all) | `document-all`; drag-lint > Generate & Export > Auto-Document Every Indexed Unit... |  |
| [Documentation policy: missing-doc, doc-placeholder, doc-malformed-summary](v152-docpol) | `lint-all` |  |
| [document](document) | `document` |  |
| [Effect Summary Legend](Effect-Summary-Legend) | procedure: `docs\wiki\Effect-Summary-Legend.md`; drag-lint > Help > Effect Summary Legend |  |
| [shared-unit](shared-unit) | `shared-unit` |  |

## Refactoring and code generation

Rename, extract, safe delete, uses cleanup and code stubs.

| Feature | Surfaces | Status |
|---|---|---|
| [--verify-edits: compile check before a rename or fix is written](verify-before-write) | `rename`; `lint` |  |
| [Allow this message](Allow-this-message) | Structure form: Allow this message; `allow` |  |
| [allow](allow) | drag-lint > Refactor > Allow a Finding on This Line...; `allow` |  |
| [change-signature](change-signature) | `change-signature`; `mcp change_signature`; drag-lint > Refactor > Change Signature...; Editor: drag-lint > Change Signature... |  |
| [Create helper class](Create-helper-class) | Structure form: Create helper class; `create-enum-helper` |  |
| [Create Overload: a second routine of the same name whose body calls the original](create-overload) | `create-overload`; drag-lint > Refactor > Create Overload...; Editor: drag-lint > Create Overload... |  |
| [create-enum-helper](create-enum-helper) | `create-enum-helper`; drag-lint > Refactor > Enum Record Helper (symbol)... |  |
| [datamodule split](datamodule-split) | `datamodule`; drag-lint > Refactor > Split Data Module...; `mcp datamodule_split_plan`; `mcp datamodule_split_preview` | experimental |
| [Extract an interface from the members used (scratch + compile gate)](extract-interface) | drag-lint > Refactor > Extract Interface...; Editor: drag-lint > Extract Interface...; `extract-interface` |  |
| [Extract constant (manual fix for magic literals)](v152-extract-constant) | `lint`; drag-lint > Refactor > Extract Constant (literal at cursor)...; Editor: drag-lint > Extract Constant (literal at cursor)... |  |
| [extract-method and create-enum-helper through the compile gate by default](fixer-compile-gate) | `extract-method`; `create-enum-helper` |  |
| [extract-method](extract-method) | `extract-method`; drag-lint > Refactor > Extract Method (selection)... (Ctrl+Alt+M) |  |
| [extract-superclass](extract-superclass) | `extract-superclass`; drag-lint > Refactor > Extract Superclass...; Editor: drag-lint > Extract Superclass...; `mcp extract_superclass` |  |
| [Fix with drag-lint (VS Code and RAD Studio)](v152-vsfix) | `lsp textDocument/codeAction`; drag-lint > Code Quality > Fix with drag-lint (finding at cursor); Editor: drag-lint > Fix with drag-lint (finding at cursor) |  |
| [font-replace](font-replace) | `font-replace` |  |
| [form-colours](form-colours) | `form-colours` | experimental |
| [form-realign](form-realign) | drag-lint > Form Check > Realign preview; `form-realign` | experimental |
| [form-remove-container](form-remove-container) | `form-remove-container` | experimental |
| [format-method](format-method) | `format-method`; drag-lint > Format This Method (Ctrl+Alt+O); Editor: drag-lint > Format This Method (Ctrl+Alt+O) | experimental |
| [Lint --fix through the compile gate](lint-fix-compile-gate) | `lint` |  |
| [Move a routine, constant, type or class member](move-member) | `move-member`; drag-lint > Refactor > Move Member...; `mcp move_member` |  |
| [Narrow parameter types (compile-gated)](narrow-param) | drag-lint > Refactor > Narrow Parameter Type...; Editor: drag-lint > Narrow Parameter Type...; `narrow-param` |  |
| [Prepare heavy initialization for lazy loading (first phase)](lazy-init) | `lazy-init`; drag-lint > Refactor > Lazy Initialization... |  |
| [Quick-Fix: Add Unit for Inline Hint (H2443) at Cursor](Quick-Fix-Add-Unit-for-Inline-Hint-H2443-at-Cursor) | drag-lint > Uses & Dependencies > Quick-Fix: Add Unit for Inline Hint (H2443) at Cursor |  |
| [Quick-Fix: Add Unit for Undeclared at Cursor (Ctrl+Alt+U)](Quick-Fix-Add-Unit-for-Undeclared-at-Cursor-Ctrl-Alt-U) | drag-lint > Uses & Dependencies > Quick-Fix: Add Unit for Undeclared at Cursor (Ctrl+Alt+U) |  |
| [Quick-Fix: Convert Public Field to Property at Cursor](Quick-Fix-Convert-Public-Field-to-Property-at-Cursor) | drag-lint > Refactor > Convert Public Field to Property at Cursor |  |
| [Reconcile Project Members (.dpr/.dproj)](Reconcile-Project-Members-dpr-dproj) | drag-lint > Uses & Dependencies > Reconcile Project Members (.dpr/.dproj)...; `reconcile-project` |  |
| [Refactoring overview](Refactoring) | drag-lint > Refactor |  |
| [Remove redundant casts (compile-gated)](redundant-cast-fix) | `lint` |  |
| [Rename a whole unit](Rename-Unit) | drag-lint > Refactor > Rename Unit...; `rename`; `mcp rename_unit` |  |
| [Rename Symbol](Rename-Symbol) | drag-lint > Refactor > Rename Symbol...; `rename` |  |
| [safe-delete](safe-delete) | `safe-delete`; drag-lint > Refactor > Safe Delete Symbol... |  |
| [undo-change](undo-change) | `undo-change` | experimental |
| [Unit Test Stub (symbol)](Unit-Test-Stub-symbol) | drag-lint > Generate & Export > Unit Test Stub (symbol)...; `generate-test` |  |
| [unwith](unwith) | `unwith`; `lint`; drag-lint > Refactor > Remove with Statement...; Editor: drag-lint > Remove with Statement... |  |
| [Uses & Deps Tab](Features) | drag-lint > Uses & Dependencies > Uses & Deps Tab -- review & apply fixes... |  |
| [Uses Audit -- interface->impl moves + unused (this unit)](Uses-Audit-interface-impl-moves-unused-this-unit) | drag-lint > Uses & Dependencies > Uses Audit -- interface->impl moves + unused...; `uses-audit` |  |
| [Uses Cleanup Preview (compiler-verified, this unit)](Uses-Cleanup-Preview-compiler-verified-this-unit) | drag-lint > Uses & Dependencies > Uses Cleanup Preview (compiler-verified)...; `uses-fix` |  |

## Component conversion

Rule-driven migration of legacy component types.

| Feature | Surfaces | Status |
|---|---|---|
| [BDE and Data.DB rule books](convrules-book-split) | `tests/dltester/areas/t4fs11/DLT.T4fs11.ConvertBookSplit.pas`; `ConvRulesEditor.exe` (Convert tab > rule book list) |  |
| [Conditional #mapping authoring](convrules-editor-mappings) | `ConvRulesEditor.exe` (Mapping > Mappings...) |  |
| [Convert Components](Convert-Components) | drag-lint > Convert Components > Convert Selected Component(s)...; drag-lint > Convert Components > Convert All of This Type on the Form...; drag-lint > Convert Components > Open Conversion Editor...; Form Designer: drag-lint: Convert Selected Component(s)...; Form Designer: drag-lint: Convert All of This Type on the Form... |  |
| [Convert progress](convrules-editor-convert-progress) | `ConvRulesEditor.exe` (Convert tab progress line) |  |
| [convert-apply #migrate (member, type and enum rename / DL_NONE)](convert-apply-migrate) | `convert-apply` |  |
| [convert-apply](convert-apply) | `convert-apply` |  |
| [convert-reemit](Maintenance) | `convert-reemit` | internal |
| [convert-scaffold](convert-scaffold) | `convert-scaffold` |  |
| [convert-validate](convert-validate) | `convert-validate` |  |
| [ConvRulesEditor](convrules-editor) | `ConvRulesEditor.exe`; `ConvRulesEditor.exe` (Conversion > Convert... (the IDE plugin starts it with --convert-request FILE and probes --write-capabilities FILE)) |  |
| [Curate rule books](convrules-editor-curate) | `ConvRulesEditor.exe` (File > Curate...) |  |
| [Examine: mark the properties a form uses](convrules-editor-examine) | `ConvRulesEditor.exe` (Conversion > Examine...); `ConvRulesEditor.exe` (Conversion > Clear marks) |  |
| [Glyph expressions (G[I/N])](convrules-editor-glyph) | `ConvRulesEditor.exe` (Mapping > Glyph expression...) |  |
| [Glyph strip stitching](convert-glyph-stitch) | procedure: `docs\wiki\convert-glyph-stitch.md` |  |
| [glyph-vacuum](glyph-vacuum) | `glyph-vacuum` |  |
| [Inherited units, ancestors first](convrules-editor-inherited-units) | `ConvRulesEditor.exe` (Convert tab > Add... (offers ancestors root first)) |  |
| [Member migration (#migrate)](convrules-editor-migrate) | `ConvRulesEditor.exe` (Work list tab > Migrate...); `ConvRulesEditor.exe` (Classes tab > Members list > Add...) |  |
| [Progress window and busy guard](convrules-editor-busy-guard) | `ConvRulesEditor.exe` (Progress window (appears by itself)) |  |
| [proptree](proptree) | `proptree` |  |
| [Qualify #convert quick fix](convrules-editor-qualify-fix) | `ConvRulesEditor.exe` (Convert tab > Qualify #convert...); `ConvRulesEditor.exe` (Convert tab > Qualify all...) |  |
| [Reindex project](convrules-editor-reindex-project) | `ConvRulesEditor.exe` (Conversion > Reindex project) |  |
| [Rule book and source encoding](convrules-editor-encoding) | `ConvRulesEditor.exe` (File > Encoding); `ConvRulesEditor.exe` (File > Save); `ConvRulesEditor.exe` (Convert tab > Convert) |  |
| [Rule chains (single-pass warning, merge / split)](convrules-editor-rule-chains) | `ConvRulesEditor.exe` (Conversion > Rule chains...); `ConvRulesEditor.exe` (File > Save (offer)) |  |
| [Scoped validation on Save](convrules-editor-scoped-validate) | `ConvRulesEditor.exe` (File > Validate); `ConvRulesEditor.exe` (File > Save) |  |
| [Unit rules (#use, #unuse, #useswap)](convrules-editor-unit-rules) | `ConvRulesEditor.exe` (Uses Units > Swap...); `ConvRulesEditor.exe` (Uses Units > Add unit...); `ConvRulesEditor.exe` (Uses Units > Remove unit); `ConvRulesEditor.exe` (Uses Units > Delete unit rule); `ConvRulesEditor.exe` (Uses Units > Derive units); `ConvRulesEditor.exe` (Uses Units > Check units); `ConvRulesEditor.exe` (Uses Units > Accept scope renames) |  |
| [Work list](convrules-editor-work-list) | `ConvRulesEditor.exe` (View > Work list) |  |

## Graphs and reports

Call graphs, dependency reports, dead code, tester spreadsheets.

| Feature | Surfaces | Status |
|---|---|---|
| [arch-diagram](arch-diagram) | `arch-diagram` |  |
| [butterfly](butterfly) | `butterfly`; drag-lint > Uses & Dependencies > Call Graph (Butterfly)... |  |
| [Call Graph (Butterfly)](Call-Graph-Butterfly) | drag-lint > Uses & Dependencies > Call Graph (Butterfly)...; `reverse-calltree` |  |
| [callgraph](callgraph) | `callgraph`; drag-lint > Uses & Dependencies > Call Tree (callers or callees, N-deep)... |  |
| [check-texts](check-texts) | `check-texts` |  |
| [Circular Dependency Report (worked example)](Circular-Dependency-Report) | procedure: `docs\wiki\Circular-Dependency-Report.md`; drag-lint > Uses & Dependencies > Circular Uses Report (cycles + fix plan)... |  |
| [Circular Uses Report (cycles + fix plan)](Circular-Uses-Report-cycles-fix-plan) | drag-lint > Uses & Dependencies > Circular Uses Report (cycles + fix plan)...; `cycles` |  |
| [Code-built menu tree and registry drift](Menu-Tree) | `menu-tree`; `menu-drift` |  |
| [code-list](code-list) | `code-list` |  |
| [Codebase health report](report) | `report` | experimental |
| [codemap](codemap) | drag-lint > Reports > Maps of the project; `codemap` |  |
| [communities](communities) | drag-lint > Uses & Dependencies > Communities...; `communities` |  |
| [component-report](component-report) | drag-lint > Reports > Components of the project; `component-report` |  |
| [coverage](coverage) | `coverage` |  |
| [Cycles fix (mechanical, compile-gated)](Circular-Uses-Report-cycles-fix-plan) | `cycles`; drag-lint > Uses & Dependencies > Fix Circular Uses Mechanically (dry run)...; View > Tool Windows > drag-lint > Uses & Deps > This project -- Circular uses (cycles --fix); Structure form: Fix this cycle (dry run)...; Structure form: Apply cycle fix...; `charts\src\Emit-Cycles.ps1` |  |
| [Cycles fix through recipe R3 (hub surface, compile-gated)](Circular-Uses-Report-cycles-fix-plan) | `cycles` |  |
| [datamodule report](datamodule-report) | `datamodule`; `datamodule`; `ask` |  |
| [deps-report](deps-report) | `deps-report`; drag-lint > Uses & Dependencies > Dependency Report (third-party rollup)... |  |
| [Export Enums (Delphi const)](Export-Enums-Delphi-const) | drag-lint > Generate & Export > Export Enums (Delphi const)...; `export enums` |  |
| [Export Graph (DOT)](Export-Graph-DOT) | drag-lint > Generate & Export > Export Graph (DOT)...; drag-lint > Generate & Export > Interactive Graph...; `graph` |  |
| [Export to Obsidian](Export-to-Obsidian) | drag-lint > Generate & Export > Export to Obsidian...; `export obsidian` |  |
| [export-texts](export-texts) | `export-texts` |  |
| [Find Dead Code](Find-Dead-Code) | drag-lint > Code Quality > Find Dead Code...; `find-deadcode` |  |
| [font-report](font-report) | drag-lint > Reports > Fonts of the project; `font-report` |  |
| [Forms for testers (CSV)](Generate-Test-Helper-CSV) | drag-lint > Reports > Forms for testers (CSV)...; `forms-csv` |  |
| [Graphs in drag-lint](Graphs-in-drag-lint) | procedure: `docs\wiki\Graphs-in-drag-lint.md` |  |
| [Halstead counts and maintainability index (metrics)](smell-rules-g60-and-halstead) | `metrics` |  |
| [Impact / Blast Radius (symbol)](Impact-Blast-Radius-symbol) | drag-lint > Uses & Dependencies > Impact / Blast Radius (symbol)...; `impact` |  |
| [import-coverage](import-coverage) | `import-coverage` | internal |
| [import-texts](import-texts) | `import-texts` |  |
| [Interface Implementors Report](interface-implementors) | `implementors`; `query implementors`; `mcp get_implementors`; `lsp textDocument/implementation`; `lsp textDocument/codeLens` |  |
| [map-report](map-report) | `map-report` |  |
| [MCP get_community](MCP-Get-Community) | `mcp get_community` |  |
| [MCP god_nodes](MCP-God-Nodes) | `mcp god_nodes` |  |
| [MCP graph_stats](MCP-Graph-Stats) | `mcp graph_stats` |  |
| [metrics](metrics) | `metrics` |  |
| [Migrate saved reports](migrate-reports) | `migrate-reports` |  |
| [Overview (first-turn summary)](Overview-first-turn) | `overview` |  |
| [pr-report](pr-report) | `pr-report` |  |
| [Project Explorer](explorer) | drag-lint > Generate & Export > Project Explorer...; `explorer` | experimental |
| [Repair order: where to start with many findings](repair-order) | `metrics` |  |
| [Reverse Call Tree (clickable, Messages window)](Reverse-Call-Tree-clickable-Messages-window) | `reverse-calltree`; drag-lint > Uses & Dependencies > Reverse Call Tree (who calls this, N-deep)... |  |
| [Reverse Call Tree (who calls this, N-deep)](Reverse-Call-Tree-who-calls-this-N-deep) | drag-lint > Uses & Dependencies > Reverse Call Tree (who calls this, N-deep)...; `reverse-calltree` |  |
| [routine-history](routine-history) | `routine-history` |  |
| [run-order](run-order) | drag-lint > Reports > Program start; drag-lint > Reports > Program end; `run-order`; `mcp run_order` |  |
| [sbom](sbom) | `sbom` |  |
| [Scan TODOs / FIXMEs](Scan-TODOs-FIXMEs) | drag-lint > Code Quality > Scan TODOs / FIXMEs...; `todos` |  |
| [Show as Graph](Show-as-Graph) | drag-lint > Uses & Dependencies > Show as Graph > Call Graph (Butterfly)...; drag-lint > Uses & Dependencies > Show as Graph > Call Tree (callers or callees)...; drag-lint > Uses & Dependencies > Show as Graph > Interface Implementors...; drag-lint > Uses & Dependencies > Show as Graph > Circular Uses (cycles, edge to break in red)...; drag-lint > Generate & Export > Show Graph (unit dependencies)...; View > Tool Windows > drag-lint > Call Graph > Show as Graph; `butterfly`; `cycles` | experimental |
| [Show in Call Graph](Show-in-Call-Graph) | Structure form: Show in Call Graph; `reverse-calltree` |  |
| [Show Wiring (Spring4D DI + DFM events)](Show-Wiring-Spring4D-DI-DFM-events) | drag-lint > Uses & Dependencies > Show Wiring (Spring4D DI + DFM events)...; `wiring` |  |
| [site](site) | `site` |  |
| [team-export](team-results) | `team-export` |  |
| [team-site](team-results) | `team-site` |  |
| [test-results](test-results) | `import-tests`; `tests` |  |
| [Top Symbols (fan-in)](Top-Symbols-fan-in) | drag-lint > Code Quality > Top Symbols (fan-in)...; `top` |  |
| [Uses Report (CSV)](Uses-Report-CSV) | drag-lint > Uses & Dependencies > Uses Report (CSV)...; `uses-report` |  |

## Diagrams and charts

Ask a question about a symbol and get a clickable chart.

| Feature | Surfaces | Status |
|---|---|---|
| [AI chart description](ai-chart-description) | `describe`; `ai-credential`; `document`; drag-lint > Reports |  |
| [ask](ask) | `ask`; drag-lint > Reports |  |
| [Chart questions](Diagrams-and-Charts) | 47 questions; `ask`; drag-lint > Reports |  |
| [Charts and the IDE](Charts-and-the-IDE) | procedure: `docs\wiki\Charts-and-the-IDE.md`; drag-lint > Reports |  |
| [Click-to-source: the draglint:// handler](Draglint-Protocol-Handler) | `protocol`; `drag-lint-open.exe` |  |
| [Compare a report with current code](compare) | `compare`; drag-lint > Reports > Compare a Saved Report or Chart with Current Code... |  |
| [drag-lint Chart panel](drag-lint-Chart-panel) | drag-lint > Reports; `drag-lint-view.exe` |  |
| [Round-trip data-flow diagram](round-trip-data-flow) | `ask` |  |
| [Where the charts find Graphviz](Chart-Graphviz-Lookup) | procedure: `docs\wiki\Chart-Graphviz-Lookup.md` |  |

## Compiler integration

Compile, fold compiler output into findings, preprocess.

| Feature | Surfaces | Status |
|---|---|---|
| [Add Missing Units to uses (whole unit)](Add-Missing-Units-to-uses-whole-unit) | drag-lint > Uses & Dependencies > Add Missing Units to uses (whole unit)...; `check-unit` |  |
| [Call edges from DelphiLSP facts](lsp-edges) | procedure: `docs\wiki\lsp-edges.md` | experimental |
| [Compile & Diagnose](Compile-Diagnose) | drag-lint > Compile & Diagnose |  |
| [Compile Buffer (unsaved)](Compile-Buffer-unsaved) | drag-lint > Compile Buffer (unsaved) |  |
| [Compile Dependents](Features) | drag-lint > Compile Dependents |  |
| [compile-check](compile-check) | `compile-check` |  |
| [Compiler messages: pass-through and overlap with our rules](compiler-messages) | `mcp run_compile_check` |  |
| [Full Compile Sweep](Full-Compile-Sweep) | drag-lint > Full Compile Sweep; `refresh-findings` |  |
| [ghost-check](ghost-check) | `ghost-check`; drag-lint > Compile Buffer (unsaved) |  |
| [ghost-recover](ghost-recover) | `ghost-recover`; About window: Recover Buffer-Compile Files |  |
| [Import Build Log](Import-Build-Log) | About window: Import Build Log...; `import-log` |  |
| [lsp-stats](lsp-stats) | `mcp lsp_stats`; `lsp-stats` | experimental |
| [preprocess-file](preprocess-file) | `preprocess-file` |  |
| [project-facts](Features) | `project-facts` |  |
| [Recover Buffer-Compile Files](Recover-Buffer-Compile-Files) | About window: Recover Buffer-Compile Files |  |
| [typefacts](typefacts) | `typefacts` | experimental |
| [verify-edit](verify-edit) | `verify-edit` |  |

## Database and Firebird

SQL scripts, live schema snapshots, ORM links.

| Feature | Surfaces | Status |
|---|---|---|
| [fb-snapshot](fb-snapshot) | `fb-snapshot` |  |
| [link-orm](link-orm) | `link-orm` |  |

## Editor integration

The RAD Studio plugin, the language server, MCP and workspaces.

| Feature | Surfaces | Status |
|---|---|---|
| [DL Console (stand-alone window)](dl-console) | `dl-console.exe` | experimental |
| [DL Console: MCP tools tab](dl-console-mcp-tab) | `dl-console.exe` (MCP tools) | experimental |
| [drag-lint Callers (dockable)](drag-lint-Callers-dockable) | drag-lint > drag-lint Callers (dockable); View > Tool Windows > drag-lint Callers; `lsp draglint/callView`; `lsp draglint/callViewLevel`; `lsp draglint/callViewUses`; `lsp draglint/callViewReach`; `lsp draglint/callViewGroup`; `lsp draglint/callViewBorder` |  |
| [drag-lint Graph (dockable)](drag-lint-Graph-dockable) | drag-lint > drag-lint Graph (dockable); `drag_lint_graph.exe` |  |
| [drag-lint Graph](drag-lint-Graph) | View > Tool Windows > drag-lint Graph |  |
| [drag-lint Options](drag-lint-Options) | drag-lint > drag-lint Options... |  |
| [drag-lint Panel (dockable)](drag-lint-Panel-dockable) | drag-lint > drag-lint Panel (dockable) |  |
| [drag-lint](drag-lint) | View > Tool Windows > drag-lint |  |
| [Editor right-click submenu](editor-context-menu) | Editor: drag-lint |  |
| [Engine heartbeat: the IDE tells a busy engine from a stuck one](heartbeat) | procedure: `docs\wiki\heartbeat.md` |  |
| [Engine isolation from user defaults (--no-user-defaults)](no-user-defaults) | `rules`; `manifest` |  |
| [Exception facts in the editor](editor-exception-facts) | `lsp`; `lsp textDocument/hover`; `lsp textDocument/codeLens`; `lsp draglint/callerCounts`; `lsp workspace/executeCommand`; `mcp get_exception_facts` |  |
| [Help line (DL page)](ide-help-line) | View > Tool Windows > drag-lint; drag-lint > Help > Help on a feature...; drag-lint > Help > All features (web) |  |
| [IDE Menu Reference](IDE-Menu-Reference) | procedure: `docs\wiki\IDE-Menu-Reference.md`; drag-lint > Help > IDE Menu Reference |  |
| [IDE theme and fonts](IDE-Theming) | procedure: `docs/wiki/IDE-Theming.md`; `tests/dltester/areas/v250idetheme25/DLT.V250idetheme25.PluginThemeGuard.pas`; `tests/dltester/areas/v280idedpi28/DLT.V280idedpi28.Windows.pas` |  |
| [ide-release](ide-release) | `ide-release` |  |
| [init: one command from a project to a wired AI client](init-verb) | `init` |  |
| [Installation](Installation) | `drag-lint.exe`; procedure: `docs\wiki\Installation.md` |  |
| [Live routine metrics (Structure form)](Structure-Live-Metrics) | drag-lint > Show Structure; `metrics` |  |
| [LSP full rule set on save](lsp-proxy-merge) | `lsp` |  |
| [LSP protocol extensions](lsp-proxy-merge) | `lsp textDocument/documentSymbol`; `lsp textDocument/implementation`; `lsp textDocument/declaration`; `lsp textDocument/rename`; `lsp textDocument/codeLens`; `lsp textDocument/semanticTokens/full`; `lsp draglint/inactiveRegions`; `lsp textDocument/inlayHint`; `lsp textDocument/prepareCallHierarchy`; `lsp callHierarchy/incomingCalls`; `lsp callHierarchy/outgoingCalls`; `lsp textDocument/prepareTypeHierarchy`; `lsp typeHierarchy/supertypes`; `lsp typeHierarchy/subtypes`; `lsp textDocument/typeDefinition`; `lsp textDocument/documentHighlight`; `lsp textDocument/foldingRange`; `lsp workspace/executeCommand`; `lsp draglint/ping` |  |
| [LSP proxy merge](lsp-proxy-merge) | `lsp` |  |
| [lsp](lsp) | `lsp` |  |
| [MCP get_neighbors](MCP-Get-Neighbors) | `mcp get_neighbors` |  |
| [MCP server](Register-MCP-Server) | `mcp find_symbol`; `mcp find_usages`; `mcp find_callers`; `mcp lint`; `mcp get_symbol_doc`; `mcp find_by_doc_tag`; `mcp find_undocumented`; `mcp get_impact`; `mcp get_neighbors`; `mcp shortest_path`; `mcp get_implementors`; `mcp get_wiring`; `mcp get_surface`; `mcp get_slice`; `mcp get_context_bundle`; `mcp get_type_at_position`; `mcp rename_symbol`; `mcp run_ast_checks`; `mcp run_compile_check` |  |
| [MCP shortest_path](MCP-Shortest-Path) | `mcp shortest_path` |  |
| [MCP tools of the command line](MCP-CLI-Tools) | `mcp find_unit`; `mcp search_text`; `mcp outline`; `mcp get_unit_usage`; `mcp find_callees`; `mcp index_status`; `mcp reindex`; `mcp safe_delete`; `mcp extract_method`; `mcp extract_interface`; `mcp lazy_init`; `mcp narrow_param`; `mcp unwith`; `mcp create_enum_helper`; `mcp create_overload`; `mcp uses_audit`; `mcp unit_cycles`; `mcp call_tree`; `mcp type_ancestors`; `mcp helpers_of`; `mcp happens_before`; `mcp flow`; `mcp repair_order`; `mcp find_deadcode`; `mcp metrics`; `mcp run_order` |  |
| [One JSON document on stdout](JSON-Output) | `cycles` |  |
| [Output encoding (--output-encoding)](output-encoding) | `sql` |  |
| [project-context](project-context) | `project-context` |  |
| [Register the MCP server (Claude Code, VS Code, Cursor)](Register-MCP-Server) | `mcp-config` |  |
| [serve](serve) | `serve` |  |
| [Setup installer](Setup-Installer) | procedure: `docs\wiki\Setup-Installer.md` | experimental |
| [Switch RAD Studio to the drag-lint proxy](lsp-proxy-merge) | `drag-lint-switch.exe` (drag-lint-switch --delphi --status) |  |
| [Switch VS Code Delphi MCP entry](lsp-proxy-merge) | `drag-lint-switch.exe` (drag-lint-switch --vscode --off) |  |
| [UI theme and fonts (stand-alone windows)](ui-theme-and-fonts) | `dl-console.exe`; `drag-lint-config.exe`; `ConvRulesEditor.exe`; `dl-field-repo.exe`; `dl-project-setup.exe`; `drag-lint-view.exe` |  |
| [VS Code extension: Problems stay current](vscode-extension) | `lsp draglint/refreshDiagnostics`; `lsp workspace/didChangeWatchedFiles` |  |
| [workspace add](workspace-add) | `workspace add` |  |
| [workspace index](workspace-index) | `workspace index` |  |
| [workspace status](workspace-status) | `workspace status` |  |

## Maintenance and diagnostics

Which databases cover what, drift checks, raw dumps, self-tests.

| Feature | Surfaces | Status |
|---|---|---|
| [About and Status](About-and-Status) | drag-lint > About; `info`; About window: Check for Updates; About window: Close; About window: For help and additional information refer to:; About window: Website (Help); About window: Copy Diagnostics (Current File); About window: Copy Report; About window: Diagnose Current State; About window: Import Build Log...; About window: Lint Buffer (Unsaved); About window: Open Plugin Log; About window: Recover Buffer-Compile Files; About window: Refresh; About window: Run AST Checks; About window: Run Diagnostics (didSave) |  |
| [ambiguous-calls](ambiguous-calls) | `ambiguous-calls` |  |
| [bench-context](bench-context) | `bench-context` |  |
| [Command Search](Command-Search) | drag-lint > Find Command... |  |
| [Compare the structure of two Firebird databases](repo-compare-db) | `repo compare-db` |  |
| [contrast-selftest](Maintenance) | `contrast-selftest` | internal |
| [Copy events and columns between grid views](repo-copy-grid) | `repo copy-grid` |  |
| [data (plug-in data modules)](data-modules) | `data` | experimental |
| [Data sources that the program connects at run time](repo-runtime-sources) | `repo runtime-sources` |  |
| [Database regeneration: plan, build and verify](repo-regen-db) | `repo regen-plan`; `repo regen-verify`; `repo regen-build`; `repo ddl`; procedure: `docs\wiki\repo-regen-db.md` |  |
| [Dataset homes for tables without a database table](tt1-dataset-homes) | `repo read-dfm`; `repo migrate`; `repo check`; `repo write-grid` |  |
| [Datasets of an inherited form or data module](repo-read-dfm-ancestor) | `repo read-dfm` |  |
| [diff](diff) | `diff` |  |
| [doc-facts-selftest](Maintenance) | `doc-facts-selftest` | internal |
| [dump-call-edges](dump-call-edges) | `dump-call-edges` |  |
| [dump-parse-uses](Maintenance) | `dump-parse-uses` | internal |
| [dump-pp-eval](Maintenance) | `dump-pp-eval` | internal |
| [dump-pp-lex](Maintenance) | `dump-pp-lex` | internal |
| [dump-refs](dump-refs) | `dump-refs` |  |
| [Enum candidates: repo enum-candidates](enum-candidates) | `repo enum-candidates` |  |
| [Enum columns to D_BYTETAG: repo alter-table --to-bytetag](repo-alter-table-bytetag) | `repo alter-table` |  |
| [Enum helper generator: repo enum-gen](enum-gen) | `repo enum-gen` |  |
| [Feature registry](Feature-Registry) | `tools\publish-release.ps1 -Version -DryRun`; procedure: `docs\wiki\Feature-Registry.md` |  |
| [featuregen](featuregen) | `featuregen.exe`; `build\_build_featuregen_local.bat builds featuregen.exe from this checkout`; `tools\featuregen-gate.ps1 -Repo -Full`; procedure: `docs\wiki\featuregen.md` | internal |
| [FIB$ reader inventory](repo-fib-readers) | `repo fib-readers` |  |
| [FIB$ table consumers (generated)](repo-gen-fib-consumer) | `repo gen-fib-consumer` |  |
| [Field repository backup formats: text, SQL, zip](repo-backup-formats) | `repo backup` |  |
| [Field repository wiki pages](repo-gen-wiki) | `repo gen-wiki` |  |
| [Field repository: adopt ORM regions](repo-adopt-regions) | `repo adopt-regions` |  |
| [Field repository: describe a table's fields](repo-describe) | `repo describe` |  |
| [Field repository: fields of a form in the IDE](field-repository-forms) | drag-lint > Field Repository > Read Field Info from Dataset; drag-lint > Field Repository > Read Field Info from All Datasets on Form; drag-lint > Field Repository > Write Field Info into Dataset...; drag-lint > Field Repository > Copy Grid Columns to Grid...; drag-lint > Field Repository > Read from Grid or Layout; drag-lint > Field Repository > Read from All Grids on This Form; drag-lint > Field Repository > Write to Grid or Layout...; drag-lint > Field Repository > Generate Calculated-Field Handlers...; drag-lint > Field Repository > Generate Grid Column Events...; drag-lint > Field Repository > Lookup Sources of This Form... |  |
| [Field repository: generated calc fields](field-repository-calc-gen) | `repo gen-calc`; `lint`; `repo check` |  |
| [Field repository: generated handlers](field-repository-handlers) | `repo gen-handlers`; `repo gen-maxlen`; `repo renumber-regions` |  |
| [Field repository: long labels and sensitive fields](repo-field-marks) | `repo long-label`; `repo sensitive` |  |
| [Field repository: ORM preservation proof and run rollback](repo-verify-preserve) | `repo verify-preserve`; `repo restore` |  |
| [Field repository: preview a change of a field](repo-preview-change) | `repo preview-change`; drag-lint > Field Repository > Preview a Change of a Field... |  |
| [Field repository: read hand-edited ORM units back](repo-read-orm) | `repo read-orm` |  |
| [Field repository: set up a dataset and its grid like another one](repo-setup-like) | `repo setup-like`; drag-lint > Field Repository > Set Up Dataset and Grid Like Another One... |  |
| [Field repository: suggest captions and widths by column name](repo-suggest-by-name) | `repo suggest-by-name`; drag-lint > Field Repository > Suggest Captions and Widths by Column Name... |  |
| [Field repository: suggest formats and alignment from the domain](repo-suggest-by-domain) | `repo suggest-by-domain`; drag-lint > Field Repository > Suggest Formats and Alignment by Domain... |  |
| [Field repository: the events of one form in every form and server module](repo-sync-events) | `repo sync-events`; drag-lint > Field Repository > Write Field Events into Dataset...; drag-lint > Field Repository > Undo Field Events of This Form |  |
| [Field repository: which side runs a field event](repo-event-side) | `repo event-side` |  |
| [Field repository](field-repository) | `dl-field-repo.exe`; `dl-field-repo-std.exe`; `repo init`; `repo info`; `repo import-fb`; `repo seed-fb`; `repo refresh-schema`; `repo import-fields`; `repo backup`; `repo restore`; `repo gen-memtable`; `repo gen-param-array`; `repo gen-orm`; `repo update-orm`; `repo upgrade-orm-headers`; `repo gen-dataservice`; `repo migrate`; `repo check`; `repo paths`; `repo gen-const`; `repo check-const`; `repo gen-orm-tests`; drag-lint > Field Repository > Open Field Repository Editor...; drag-lint > Field Repository > Refresh Schema from Database...; drag-lint > Field Repository > FDMemTable from CSV...; drag-lint > Field Repository > Generate / Update ORM Source...; drag-lint > Field Repository > Generate DataService Units...; drag-lint > Field Repository > Param Array Assistant...; `repo` |  |
| [Generate grid column event handlers from the field repository](repo-gen-events) | `repo gen-events` |  |
| [Generate the lookup layer interface unit from the field repository](repo-gen-lookup-layer) | `repo gen-lookup-layer` |  |
| [Grid column editors in the field repository](grid-column-editors) | procedure: `docs\wiki\grid-column-editors.md` |  |
| [info](info) | `info` |  |
| [Library Drift Check](Library-Drift-Check) | drag-lint > Index & Maintenance > Library Drift Check...; `library-drift` |  |
| [Lookup caches and what fills them](repo-lookup-caches) | `repo read-dfm`; `repo migrate`; `repo check` |  |
| [Lookup layer SDK (interface, fake, conformance suite)](lookup-layer-sdk) | `sdk\pascal\lookup\tests\DLLookupLayerConformanceTests.dpr` |  |
| [Maintenance](Maintenance) | procedure: `docs\wiki\Maintenance.md` |  |
| [manifest where / migrate (installed layout v2)](installed-layout-v2) | `manifest where`; `manifest migrate` |  |
| [Memory tables: record which table fills them](repo-read-origins) | `repo read-origins` |  |
| [One check for a build server: do repository, database, forms and units agree](repo-check-all) | `repo check-all` |  |
| [Open Plugin Log](Open-Plugin-Log) | About window: Open Plugin Log |  |
| [Per-table ALTER from the field repository](repo-alter-table) | `repo alter-table` |  |
| [Project settings](project-settings) | `settings list`; `settings get`; `settings set`; `settings unset`; `settings`; procedure: `docs\wiki\project-settings.md` |  |
| [Read a form into the field repository](repo-read-dfm) | `repo read-dfm` |  |
| [Read grid columns into the field repository](repo-read-grid) | `repo read-grid` |  |
| [Reconcile field properties across forms](repo-reconcile) | `repo reconcile`; `repo migrate` |  |
| [resolve-uses](Maintenance) | `resolve-uses` | internal |
| [selftest](Maintenance) | `selftest` | internal |
| [sql](sql) | `sql` |  |
| [stop-now](Features) | `stop-now` |  |
| [test-store-freshness](Maintenance) | `test-store-freshness` | internal |
| [Verified database backups and their purge](repo-db-backup) | `repo backup` |  |
| [Where a field is used](repo-field-usage) | `repo field-usage` |  |
| [Which dataset a lookup field takes its values from](repo-lookup-source) | `repo lookup-source` |  |
| [Write grid columns from the field repository](repo-write-grid) | `repo write-grid` |  |
| [Write the field repository into a form](repo-write-dfm) | `repo write-dfm` |  |

## Uses and Dependencies

Which units a unit needs, where they go in uses, and the cycles they make

| Feature | Surfaces | Status |
|---|---|---|
| [Auto uses on save (VS Code)](vscode-extension) | `lsp textDocument/codeAction` |  |
| [Files that no project uses](unused-files) | `reconcile-project` |  |
| [Missing unit in uses (unit-missing-from-uses)](unit-missing-from-uses) | `lint`; `lsp textDocument/codeAction` |  |

## Documentation and guides

Short guides that take a new user from download to first results.

| Feature | Surfaces | Status |
|---|---|---|
| [For users of Pascal Analyzer](for-pascal-analyzer-users) | procedure: `docs/wiki/for-pascal-analyzer-users.md` |  |
| [OrderDesk, the demo program](OrderDesk-Demo) | procedure: `demos/OrderDesk/README.md` |  |
| [Quick Start (10 minutes)](Quick-Start) | procedure: `docs/wiki/Quick-Start.md` |  |

---

*Generated by `featuregen build --all` from `features\`; counts come from `drag-lint rules --json` at generation time. Do not edit by hand.*
