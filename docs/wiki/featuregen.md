# featuregen

`featuregen.exe` owns the feature registry (`features\`) and generates every page that is
built from it. It replaced the PowerShell scripts `tools\feature-registry.ps1`,
`tools\build-feature-pages.ps1` and `tools\FeatureRegistry.psm1` at the cut-over (the
outputs it writes are byte-identical to what those scripts wrote; the golden files under
`src\tools\featuregen\tests\fixtures\golden` are the proof). It is a developer tool: it
needs a repository clone, and it is never part of a release package -- the payload guard
(`DLTester DLT.T4e4.ReleasePackPayloadGuard`) fails if `pack-lint-release.ps1`
ever names it.

Source: `src\tools\featuregen\`. Build: `build\_build_featuregen_local.bat` (Win64; the exe
is `src\tools\featuregen\featuregen.exe`, gitignored). Tests: `build\_build_featuregen_tests_local.bat`
then `src\tools\featuregen\tests\FeatureGenTests.exe`, or `tests\autotest\run_featuregen_tests.ps1`.

Tests read the live engine from the environment variable `FEATUREGEN_TEST_ENGINE` (fallback: the main-tree `drag-lint.exe`) and keep their scratch files in a per-run folder under the temp directory.

Lint: featuregen has no `.dproj`; its index is a directory index. After an edit run
`drag-lint.exe index src\tools\featuregen --db src\tools\featuregen\_D-RAG\featuregen.sqlite` and
`drag-lint.exe lint-all --db src\tools\featuregen\_D-RAG\featuregen.sqlite --enable magic-literal,multiple-statements-per-line,commented-out-code`
(expected: 0 findings; `drag-lint-lint.json` beside the sources holds the naming setting).

## Verbs

Every verb takes `--repo <dir>` (default: found above the current directory) and the ones that
read the live surface take `--engine <drag-lint.exe>` (default
`third_party\dll-win64\drag-lint.exe`). In a separate worktree there is no deployed exe: pass `--engine <worktree>\src\cli\Win64\Debug\drag-lint.exe` (the tree's own build) on every `build` / `check` run, or set `DRAGLINT_EXE` for `tools\featuregen-gate.ps1` (it picks that file, else the deployed exe, else the tree's own Debug build). Another engine's harvest rewrites `site-pages.json` and the help pages (churn), so never build with a foreign engine. `featuregen --help` is the full list. `featuregen` is not on PATH: call `src\tools\featuregen\featuregen.exe` from the repo root.

| Verb | What it does |
|---|---|
| `build` | write the wiki pages, the README / AI-USAGE blocks, `manifest.json` and `cli-reference.md`; `--site` the website set `WWW\help\dl\` and `site-pages.json` (each `index.json` row: id, title, summary, group, order, since, file, then `menus` = the ide-menu paths, `context` = the ide-context surfaces as `Host > Caption`, `verb` = the first cli verb, `""` when none); `--all` both; `--check` writes nothing and exits 1 when any output would change |
| `check` | the registry guard: A well-formed, B live -> registry, C registry -> live, D every generated output current, E staleness notes; `--level wellformed` is check A alone. B and C compare the FULL `ide-menu` path with the code-built menu tree the engine's `menu-tree --format json` reads (`src\delphi-plugin\dclDragLintWizard.dproj` + its `_D-RAG` index, kept current by `tests\battery.bat prepare`): a moved item fails C (`moved -- now at <path>`), an unregistered item fails B with its full path, submenus / headers / separators are never "unregistered" and an exemption for one of them is reported as redundant; a dynamic caption is a note, never a guess. An engine without `menu-tree` (older than 1.33.0) falls back to the flat caption harvest and the leaf-only comparison; a stale or missing plugin index is a B finding that names the `index` command |
| `add` | register a feature; an unknown group or team is refused unless `--new-group` / `--new-team` creates it; `--help-what` / `--help-when` / `--help-example` (and `--help-flags` when the cli surface lists flags) are required -- see Verbose help and screenshots |
| `update` | change fields of one entry (`--set "field=value ;; field2=value2"`) |
| `find`, `blast-radius` | search the registry; list what a menu path, verb, wiki page or group touches |
| `move-menu` | rename a menu prefix everywhere (use `--what-if` first) |
| `deprecate` | mark an entry deprecated, optionally superseded |
| `normalise` | rewrite entries into canonical JSON |
| `import-help` | seed usage / flags / pitfalls of cli entries from the engine `--help`; never overwrites a field, never verifies; `--blocks` freezes each verb's help lines into its entry (`help`, `helpOrder`; see below), `--dry-run` previews |
| `dedupe-shared-verb --verb <verb>` | strip from every other entry the cli usage line and flags byte-identical to the entry named `<verb>` (the shared verb's owner), keeping each entry's own example, differing usage and differing flags; `--dry-run` previews; a re-run changes nothing |
| `audit` | one line per gap: thin entries, stale verification, changed surface; `no-access` = a shipped or experimental entry with no IDE surface (ide-menu, ide-context, ide-about, tool-window) and no `access` review |
| `review-access` | record that an entry with no IDE surface was reviewed: `--id a,b --access cli-only\|repo-tooling\|standalone-app --by <TEAM>` sets `access` and `accessReviewed {date, by}`; every id is checked before the first write |
| `verify` | stamp an entry as verified: `--id <id> --by <TEAM>` records date, who, build and a hash of its live surface |
| `shots` | one `id<TAB>n<TAB>state<TAB>file` line per screenshot: `present`, `missing` (a `shots[]` row with no file) or `undeclared` (a file in `features\shots\` no entry lists); `--missing` lists only the missing ones, `--json` an array; exit 0 always |

Outputs are 7-bit ASCII with CRLF line ends, written only when the bytes differ, with no
dates in them. A non-ASCII character in a rendered output fails the build and names the
entry and the field.

## Gates

`tools\featuregen-gate.ps1` runs `featuregen build --all --check`; `publish-wiki.ps1`,
`publish-release.ps1` and `pack-lint-release.ps1` call it before they publish or pack.
The DLTester unit `DLT.Ps2606a.FeatureRegistryGuard` (`tests\battery.bat run --run` with that name) runs `check --level full` and the same
build check in the battery. An engine without its `rules` folder stops every command that asks it, before a page is written. A missing `featuregen.exe` or engine is a failure that names the
path -- never a pass. When only the plugin index is missing or stale, `check` fails with the command
that builds it, notes which checks did not run, and still runs the prose and staleness checks.

`featuregen.exe` itself refuses (message, exit code 1, nothing done) when a source it is built from
(`src\tools\featuregen\*.pas` / `*.dpr`, the console model unit) is newer than the exe, `FEATUREGEN_EXE`
included. Every command but `check` also refuses a registry entry with a key, surface type or example kind
the build does not know (`check` reports those itself): it would drop it from the generated outputs.

## Docs-drift checks (C1-C4)

`check --level full` also judges the PROSE a reader sees -- each entry's text and its wiki page --
against the product, so a renamed flag, a moved log or a promise that shipped cannot sit on a
page unnoticed (ki-docscheck; found by the ki-help pass: `-OutRoot` for `--out-root`, a log
path without `logs\`, "Planned" for a shipped verb). They live in `FeatureGen.DocsCheck.pas` and
run from `CheckProse`, because that routine already walks every entry text and wiki page beside
the harvested engine `--help`. Findings print as `C: C<n> <id>: ...`.

| Check | Rule |
|---|---|
| C1 | A `--flag` written in a backtick span or fenced line that starts `drag-lint <verb>` must be on that verb's `--help` block (usage line plus its continuation lines) or be a global flag (a `--flag` line outside every verb block). A span that opens a table row or list item with `--flag` is judged against the cli verbs of its page's entries. `--help` and `--version` always pass; a verb the help does not list is check B's business. |
| C2 | A quoted `%LOCALAPPDATA%` / `%APPDATA%` / `%TEMP%` / `%USERPROFILE%` / `%PROGRAMDATA%` path must occur in the product sources (every source file except `docs`, `WWW`, `features`, `third_party` and any `tests` / `fixtures` folder). The part after the variable is searched, cut at the first `<placeholder>` or `*`; comments count, because a documented path in the code is the contract. |
| C3 | "Planned", "until then", "not yet" or "coming" (whole words, any case) in the prose of an entry whose status is `shipped`. |
| C4 | A NOTE, never a failure (the first 12 entries; `check --all` lists every one): `docs-stale:` lists shipped entries verified before the newest commit that touched their verb's source (the unit named after the verb, e.g. `DRagLint.Charts.Ask.pas` for `ask`, or `sources` in `docs-check.json`). Needs `git` on PATH and a git checkout. |

Public names (check A, every level): entry text (every string but a surface path, so usage, flags and help lines too) and every hand-written page under `docs\wiki` must not name an internal project, a work-stream id or a work-stream path. The forbidden shapes and the allowed real CLI tokens (`--hook micronite`) are data in `features\public-names.json`; an allow row without a `why` is a failure. Test: `Names.*` in `FeatureGenTests.dpr`.

Waiving an intentional example: a row in `features\docs-check.json`,
`{ "check": "C1", "where": "<entry id, or wiki page stem for page text>", "token": "--flag", "why": "<reason>" }`
(token: the flag, the path as written, or the phrase in lower case). A row with no `why` is a
failure; a row that matches nothing is a note (`docs-check: allow row ... matched nothing`), so
fixed pages shed their rows. The same file's `"sources": { "<entry id>": [ "src/...", ... ] }`
replaces C4's naming convention for that entry. Tests: `Docs.C1` - `Docs.C4` and `Docs.E2E` in
`FeatureGenTests.dpr`, each with a stale fixture that must fail and a clean control that must pass.
## The self-verify rule

A commit that adds or changes a feature updates ITS OWN entry (usage, flags, steps,
questions, wiki page) and runs `featuregen verify --id <its id> --by <TEAM>`. Never verify another
team's entry; report it to its owner instead. `verify` records the build version and a hash
of the live surface, so `featuregen audit` reports "surface changed since verified" when the
help line or flags move afterwards.

## The `--help` verb reference (P7)

The verb reference of `drag-lint --help` (everything under `Usage:`) is generated from the registry,
not typed into the CLI source. Each `cli` surface may carry two fields:

* `help` -- the verbatim help lines of that verb (usage line, flag lines, notes), as an array of strings;
* `helpOrder` -- its position in the reference (1 = first block under `Usage:`).

`featuregen build --all` renders them into `src\cli\DRagLint.CLI.HelpText.pas` (`WriteVerbReference`, one
`Writeln` per line, literals split under the compiler's 1023-character limit). The COMMON QUESTIONS banner and
the trailer (Databases, Defaults, ...) stay hand-written in `DRagLint.CLI.pas`. The generated unit is never
edited by hand; the generator marks `WriteVerbReference` with a reviewed `method-too-long` marker because its
length follows the verb count.

Seeding: `featuregen import-help --blocks` reads the live `--help`, claims each usage line for one entry (an entry
whose id is the verb, or `verb-sub`, wins over a feature entry that merely runs the verb; a usage line already
claimed gives the second entry NO block; a surface that held a block before the run is served before all of those, so a re-run keeps each block with its owner) and writes `help` / `helpOrder`. It forgets earlier blocks first, so it
is repeatable. Only public entries (not `internal` / `planned` / removed) take blocks. Guard:
`FeatureGenTests` pins the claim order, and the frozen fixture
`src\tools\featuregen\tests\fixtures\help-verb-reference-1.33.0.txt` is checked by Help.FrozenBannerPreserved: every line of it must still appear, in order, in featuregen's own verb-reference render (insertions are allowed; no exe is read).

## Verbose help and screenshots

Owner ruling 2026-12-22. Every shipped, experimental or internal hand entry carries a verbose
`help` object; the title, summary and intro stay short, `help` is where a reader learns to use the feature.

| field | required | what goes in it |
|---|---|---|
| `help.what` | yes, 80+ chars | what the feature does and what comes back, NAMING ITS COMMAND: `drag-lint <verb>`, the full menu path (`drag-lint > About`), the caption, the MCP tool name, the keys, the LSP method, the exe or the script |
| `help.when` | yes, 40+ chars | the situation that calls for it -- the question a user has when they need it; not the title again |
| `help.example` | yes, 20+ chars | one worked example: the command line (in a fenced block) or the clicks, and what the answer looks like |
| `help.flags` | when a cli surface lists flags (and `noFlags` is not set) | the flags that matter in practice and why; the full table is rendered from `surfaces[].flags` anyway |
| `help.more` | no | further paragraphs, in order |

The texts are markdown (backticks, fenced blocks; no raw HTML, 7-bit ASCII). The checks (`check` A, and `add`
before it writes) refuse: a missing `help`, a field
under its minimum, `what` / `when` / `example` repeating the title, summary or intro, `when` repeating `what`,
missing `flags` where they are due, and a `help` that names none of the entry's commands.

**No backlog.** Every shipped, experimental or internal hand entry carries help; the exemption list that
let the 449 older entries through (`features\help-backlog.json`) was deleted when their help was written.
A new entry without help fails `check` A.

**Screenshots.** A file per shot, `features\shots\FEATURE_<id>_SHOT<n>.png` (or `.svg`, `.jpg`; that order
wins), `<id>` exactly as registered, `n` from 1, any count. The folder is git-ignored: shots have no history,
a retake overwrites the file, and a shot is retaken only when a feature change makes it wrong. In the entry,
`{{shot:n}}` inside any help text places shot n, and `shots[]` holds one row per shot:
`{"n": 1, "caption": "...", "alt": "..."}` (both required; caption is printed under the image, alt is the text
for a reader who cannot see it). A marker without a row, a row no marker places, or a number used twice is a
check failure. A row whose FILE is missing is never a failure: the website page drops that marker, `check
--level full` prints a `shots:` note, and `featuregen shots --missing` lists it for the next screenshot run.

**Where they go.** `featuregen build --site` rescans `features\shots\` on every build, so the page of each
feature shows exactly the shots that exist: it renders the help as the sections What it does / When to use it
/ Example / Flags that matter (plus the `more` paragraphs), turns each marker into the image and its caption,
and copies the file to `WWW\help\dl\features\shots\`. README and wiki pages link that website copy
(`https://www.delphi-rag-lint.com/help/dl/features/shots/<file>`), never the git-ignored local file.

Worked examples: `outline` (cli with flags, one shot), `about-and-status` (IDE window plus `drag-lint info`,
one shot), `mcp-get-neighbors` (an MCP tool, no shot).
## Entries with no IDE surface (`access`)

A shipped or experimental entry that no IDE menu, context menu, About button or tool window reaches must say WHY, so a missing menu is a decision and not an oversight. `featuregen review-access` sets two optional entry fields: `access` (cli-only = a verb only, repo-tooling = a script or gate run from a clone, standalone-app = a separate program with its own UI) and `accessReviewed` {date, by}. `audit` reports `no-access` until one is set. An entry that gets an IDE surface later drops the field.

## Verbs that take no flags (noFlags)

`audit` reports `no-flags` for a cli surface that lists no flags. A verb that genuinely takes none (`ghost-recover`, `selftest`, `contrast-selftest`) says so with the optional entry-level field `noFlags: true` (boolean, in `entry.schema.json`); `audit` then skips `no-flags` for that entry. Any other entry with no flags still gets `no-flags`. The marker is the entry owner's claim: remove it when the verb gains a flag.

## This entry

`featuregen` is registered as an `internal` entry owned by CONVERTER (the stream that
built it), so it is not advertised on the website; its surfaces are the exe, its build
script, the gate script and this page.
