# Graph rationale nodes (G15) -- design

Lane G15S, 2026-12-20/21. Design and research only; no engine code. Row: `### G15` in
`C:\TEMP\claude\lanes\v171\PLAN-210-GRAPH.md` (2.2). Owner ruling Q-G1 (2026-12-20): YES to comment rationale nodes in the
graph, on two conditions: (a) it is documented EXACTLY what makes a comment a rationale node; (b) find out whether other
packages do it. Section 1 answers (b); sections 2-4 answer (a).

**No extraction change, no re-parse.** Every input is already in the index: `comment_facts` (every comment of every
indexed `.pas`/`.dpr`/`.inc`, with its anchor symbol, since 1.51) and `symbol_docs.remarks`. The row's stop condition
("if comments are not stored, the row stops") does not fire. `DRAGLINT_EXTRACTOR_VERSION` stays.

## 1. Research: who else does this

| Tool | What it extracts | Trigger syntax | Where it shows |
|---|---|---|---|
| **graphify** (Graphify-Labs, v8; GDK Delphi fork inherits it) | Inline rationale comments + docstrings as graph NODES | Line starts with `# NOTE:`, `# IMPORTANT:`, `# HACK:`, `# WHY:`, `# RATIONALE:`, `# TODO:`, `# FIXME:` (JS/TS: `// NOTE:`, `* WHY:` ...). Case-sensitive `startswith`, colon required. Docstrings: first string statement > 20 chars, skipped in generated files (`DO NOT EDIT`, `@generated`, ...). ADR/RFC tokens in comments -> `cites` edge. | `graph.json`: node `file_type: "rationale"`, id `<stem>_rationale_<line>`, label whitespace-normalised and cut to 80 chars at a word boundary, secrets redacted first; edge `rationale_for`, rationale -> code, `EXTRACTED`, weight 1.0. **Comments attach to the FILE node** (no enclosing-symbol lookup); docstrings attach to their class/function. |
| Doxygen | `\todo`, `\bug`, `\test`, `\deprecated` (xref lists); `\note`, `\remark`, `\warning`, `\attention`, `\par` (paragraphs) | Explicit command in a doc comment (`\todo` or `@todo`), case-sensitive | Symbol's page paragraph; `\todo`/`\bug` also on a global "Todo List" / "Bug List" page (`GENERATE_TODOLIST`, `GENERATE_BUGLIST`). No graph node. |
| Delphi IDE To-Do List | `{ TODO ... }` / `{ DONE ... }` items with owner, category, priority | `{ TODO [N] [-oOwner] [-cCategory] : text }`, also `//` form; case-insensitive keyword | View > Tool Windows > To-Do List, per project/unit. No graph. |
| JetBrains IDEs | TODO patterns | Regex, default `\btodo\b.*` and `\bfixme\b.*`, case-insensitive, user-extendable | TODO tool window, scrollbar marks. No graph. |
| VS Code Todo Tree (ext.) | Tag comments | Configurable tags, default `TODO FIXME BUG HACK XXX [ ] [x]`, regex after the comment opener | Tree view + editor highlight. No graph. |
| ESLint `no-warning-comments` | Warning comments | `terms` default `todo, fixme, xxx`, `location: start` (default) or `anywhere`, case-insensitive | Lint finding. |
| Pylint W0511 `fixme` | Open-work notes | `notes` default `FIXME, XXX, TODO` (+ `notes-rgx`) | Lint finding. |
| SonarQube S1135 / S1134 | TODO / FIXME tags | Keyword in a comment, case-insensitive | Issue (code smell / tech debt). |
| CodeQL | `Comment` / `JavadocTag` classes queryable in every language pack; stock "TODO comment" style queries | Query-defined (regex over comment text) | Query results / alerts; no node in a published graph. |
| SciTools Understand | Comments associated to entities ("before"/"after" association options), comment metrics | Position relative to the declaration | Entity info browser, API `ent.comments()`. No TODO node. |
| NDepend | Comment metrics (`NbLinesOfComment`, `PercentageComment`) | None (counts only) | Metrics / CQLinq. No comment nodes. |
| Sourcegraph (SCIP) | Doc comments as `SymbolInformation.documentation` (Markdown) | Language indexer's doc-comment rule | Hover / search. No rationale or TODO node. |
| GitNexus | Code nodes (file, folder, function, class, ...) in a property graph | -- | No comment/rationale node type found in its published schema (medium confidence). |
| drag-lint today | `todo-comment` lint (TODO/FIXME), `doc-tags`, `query --text` over comments, hover shows `<remarks>` | `TodoMarker` (V151.TXT.Support.pas:322): first word after the delimiter run, `TODO`/`FIXME`, all capitals OR followed by `:`/`(`; YADF/MM stubs excluded; wrapped prose excluded (`TodoContinuesProse`) | Lint finding; no graph node. |

**Answer to (b):** only graphify puts rationale comments into a graph; everyone else lists TODO-style tags (IDE windows,
linters) or keeps doc paragraphs on the symbol's page (Doxygen, SCIP). graphify's rule is coarse (fixed prefix + colon,
attached to the FILE). drag-lint can do better at zero extra cost because the index already knows the anchor symbol of
every comment. Sources: github.com/Graphify-Labs/graphify (README, `graphify/extract.py` `_RATIONALE_PREFIXES`,
`_extract_python_rationale`, `_extract_js_rationale`), its v0.2.0 release notes ("Mine the 'why'"); tool manuals for the
others (Doxygen commands, ESLint, Pylint, Sonar rules, Embarcadero To-Do List).

## 2. Trigger: exactly what makes a rationale node

A rationale node is made from ONE `comment_facts` row (or one `symbol_docs.remarks`, section 2.4) when ALL of 2.1-2.3 hold.

### 2.1 The marker test (one comment row)
1. Take the row's `text`. Skip the opener's own delimiter run: the characters `/`, `*`, `!` after `//`, `///`, `(*`, and the
   `{` itself (same skip as `TodoMarker`). Then skip blanks and tabs.
2. `///` rows only: skip a leading run of the DocInsight tags `<summary>`, `<remarks>`, `<para>` (each optionally followed
   by blanks), so `/// <para>WHY NOT A MEMO: ...` is tested at `WHY`.
3. Read the first WORD (letters only). It must be one of the markers in the table below, compared case-insensitively.
4. **Case rule (the same as `todo-comment`):** the word is written in ALL CAPITALS, OR the character right after it is
   `:` or `(`. So `NOTE ...`, `Note: ...`, `note(alex): ...` trigger; `Note that ...`, `why does ...`, `todo items` do not.
5. After the marker (and an optional `(owner)` group and the `:`), at least 3 non-blank characters remain. A bare
   `// TODO` or `{ NOTE: }` makes no node.

A marker anywhere else (mid-sentence, the second paragraph of a `{ }` block) is NOT a trigger. Each `//` and `///` line is
its own row, so a marker at the start of any such line counts; a `{ }` / `(* *)` comment is tested at its opener only.
Write the marker first. Free text such as "because ..." is NOT a trigger (983 comments in drag-lint's own index contain
"because"; no exact rule separates rationale from prose).

### 2.2 Markers and their class
| Class (`dl_marker_class`) | Markers | Default |
|---|---|---|
| `rationale` | `NOTE`, `WHY`, `RATIONALE`, `IMPORTANT`, `HACK`, `WORKAROUND`, `WARNING` | on |
| `work` | `TODO`, `FIXME`, `XXX`, `BUG` | on |
| `done` | `DONE` (Delphi To-Do List closed item) | off |

`TODO` / `FIXME` rows use `TodoMarker` and `TodoContinuesProse` UNCHANGED (move them to a shared unit, do not copy them),
so the graph's TODO/FIXME nodes and the `todo-comment` findings are the same set by construction, including the stub
exclusions (`-o YADF`, `-c MM`). The Delphi To-Do syntax `{ TODO 2 -oAlex -cParser : text }` passes 2.1 (the options are
kept in the node text; `dl_owner`/`dl_category`/`dl_priority` are filled from `-o`/`-c`/the number).

### 2.3 Exclusions (never a node)
* The row lies inside a `<!-- drag-lint:auto BEGIN -->` .. `END` region (generated by autodoc).
* The row carries a review marker (`dl:ok`, `dl:bk`) -- see 2.4 `review`.
* The file is not a member of the indexed project (library rows; a project DB has none anyway).
* A compiler directive `{$...}` (not a comment row in `comment_facts`; stated for completeness).

### 2.4 Opt-in sources (off by default)
* `remarks` -- one node per symbol whose `symbol_docs.remarks` is non-empty AFTER removing the drag-lint:auto block and
  the tags; attached to that symbol (`EXTRACTED`). Off by default: drag-lint's own index has 18,617 non-empty remarks,
  17,334 of them holding an auto block; 3,989 carry human text only.
* `review` -- `dl:ok` / `dl:bk` reasons (2,938 rows in drag-lint's own index); text = the part after `--`. These justify a
  lint suppression, not a design, so they are off unless asked.
* `done` -- see 2.2.

Measured on drag-lint's own index (2.0, first word of every non-doc-tag comment row, before the case rule): Why 43,
WHY 38, NOTE 12, why 11, note 9, Note 6, Bug 6, others <= 3. After the case rule a few dozen nodes on 739 files: the default
set is low-noise. Measure a legacy project (ORM3) during implementation and record the count in the wiki page.

## 3. Placement (which symbol the node explains)
From `comment_facts.anchor_kind` / `anchor_symbol_id` (decided at index time, `DRagLint.Index.CommentFacts`):

| anchor_kind | Attached to |
|---|---|
| `next-declaration` | the declaration directly below (the anchor symbol) |
| `end-of-line` | the symbol declared on that line, else the routine whose body holds the line |
| `statement` | the innermost routine whose body holds the comment |
| `block` (no anchor) | the unit (file) node |

If the anchor symbol is not a node at the chosen level (local variable, parameter, constant, global variable; field or
property without `--members`), walk its owner chain to the first exported node, else the unit. At `--level unit` every
rationale attaches to its unit. A run of touching own-line `//` / `///` rows below the marker row, same kind and same
anchor, continues the node's text until an empty comment line, another marker row, 8 lines or 600 characters.

## 4. Output shape

Flag (all four formats): `--rationale none|default|all|<class,...>` where classes are `rationale,work,done,remarks,review`;
`default` = `rationale,work`; `all` = every class. `--rationale-max N` (default 5000): extra nodes are counted, not written.
`--name` keeps a rationale node when its target node survives. Proposed defaults (Q-G15-1 below): ON (`default`) for
`--format graphify` (graphify does it by default); OFF for `json`, `dot`, `html`, so existing outputs keep their bytes.

**graphify** (`DRagLint.Report.Graphify.pas`, NodeJson/LinkJson), graphify-compatible names:
```json
{"id":"src/core/Foo.pas::rationale::L120","label":"WHY: the cache is per DB, not per process ...","file_type":"rationale",
 "source_file":"src/core/Foo.pas","source_location":"L120","dl_kind":"rationale","dl_marker":"WHY",
 "dl_marker_class":"rationale","dl_text":"<full text, <= 600 chars>","dl_anchor":"next-declaration","dl_qname":"Foo.TCache"}
{"source":"src/core/Foo.pas::rationale::L120","target":"<id of Foo.TCache>","relation":"rationale_for",
 "confidence":"EXTRACTED","source_file":"src/core/Foo.pas","source_location":"L120","weight":1,"dl_confidence":"certain",
 "dl_qname":"Foo.TCache"}
```
Label: whitespace collapsed, cut to 80 characters at a word boundary with `...` (graphify's rule). Every rationale edge is
`EXTRACTED`: the anchor is a stored fact, not a guess. Header: `graph.drag_lint.rationale` = counts per class + `dropped`.

**json** (`drag-lint.graph/1`): `rationale_nodes` (`id, file, line, end_line, marker, class, owner, text, anchor`) and
`rationale_edges` (`from` node, `to` = qname or unit, `anchor`), beside `text_nodes` / `text_edges`.

**dot / html:** `shape=note`, light-yellow fill, dotted edge to the target, legend row "note = rationale comment"; html adds a
"Show rationale" checkbox (pure CSS, like "Show text nodes"), on when `--rationale` is given. Mermaid: not in scope.

Determinism: nodes sorted by (file, line); the same index gives the same bytes. No secret redaction (graphify redacts):
the text is the user's own source, as with `--with-docs`; Q-G15-2.

## 5. Tests (DLTester area `v220rationale`, failing first)
Fixture `tests\fixtures\rationale-g15\` (one small `.dproj` + 3 units), each case one assertion on graphify json AND json:
1. `// WHY: ...` above a method -> 1 node, edge to the method (`next-declaration`).
2. `x := 1; // HACK: ...` -> edge to the enclosing routine (`end-of-line`).
3. `// NOTE: ...` inside a body -> routine (`statement`); `{ NOTE: ... }` between routines with a blank gap -> unit (`block`).
4. Case rule: `// Note that ...`, `// why not`, `// todo items` -> 0 nodes; `// Note: x y z`, `// NOTE x y z` -> 1 each.
5. Mid-comment marker `{ text.\n\n  WHY: ... }` -> 0 nodes (positive control: same text at the opener -> 1).
6. `/// <para>WHY NOT: ...` -> 1 node; `/// <remarks>` only -> 0 by default, 1 with `--rationale remarks`, and the
   auto block alone -> 0.
7. `{ TODO 2 -oAlex -cParser : wire it }` -> work node, owner/category/priority filled; `{ TODO -oYADF ... }` -> 0;
   `{ DONE : x }` -> 0 by default, 1 with `--rationale done`.
8. Parity: on the fixture AND drag-lint's own DB, the set of (file, line) of `work` TODO/FIXME nodes == `lint --rule
   todo-comment` findings (guard against the shared predicate drifting).
9. `dl:ok` row -> 0 by default, 1 with `--rationale review`; a marker inside an auto region -> 0.
10. Anchor is a local variable / a field without `--members` -> edge goes to the owner routine / class.
11. `--level unit` -> edge to the unit; `--rationale none` -> byte-identical to today's output (golden).
12. `--rationale-max 1` with 3 candidates -> 1 node, header `dropped: 2`.

## 6. User doc page outline (`docs\wiki\Graph-Rationale-Nodes.md`, linked from Export-Graph-DOT.md)
1. What it is (one paragraph, the graphify comparison).
2. **Exactly what triggers a note** -- 2.1 to 2.3 verbatim as a checklist + the marker table + 6 do/don't examples.
3. Which symbol a note attaches to (the section 3 table).
4. Turning it on/off: `--rationale`, `--rationale-max`, defaults per format.
5. What it looks like: one graphify node + edge, one dot picture.
6. Limits: marker must open the comment; "because" prose is not read; no redaction.
featuregen: update entry `export-graph-dot` (flags, usage, question "why is my comment not in the graph?"), `build --all`.

## 7. Owner questions
* **Q-G15-1** Default ON for `--format graphify` only (proposed), or opt-in everywhere?
* **Q-G15-2** Redact secret-looking tokens in rationale text (graphify does), or not (proposed: no, user's own source)?
* **Q-G15-3** `WARNING` and `BUG` in the default set (proposed yes), `review` (dl:ok) off (proposed)?

## 8. Size and owner of the work
2.2, one sonnet lane after this spec: shared marker unit (move `TodoMarker`/`TodoContinuesProse`), reader over
`comment_facts` + `symbol_docs`, the four writers, the fixture area, docs. About 3 h. No extractor/resolver re-pin.
