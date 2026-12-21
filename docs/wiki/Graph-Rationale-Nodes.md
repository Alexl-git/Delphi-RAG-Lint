# Rationale notes in the graph

`drag-lint graph` draws the comments that say **why** the code is the way it is (NOTE, WHY, HACK ...) or what is still open
(TODO, FIXME, BUG) as **note nodes**, linked to the code they explain. Nothing is guessed and nothing is stored again: the
index already keeps every comment of every `.pas`, `.dpr` and `.inc` file together with the declaration it belongs to.

graphify, the graph tool whose file format `--format graphify` writes, does the same with a fixed prefix and attaches every
note to the file. drag-lint attaches a note to the **symbol** its comment explains. No other package we know of puts such
comments into a graph; IDE To-Do lists, linters and doc generators only list them.

Notes are **on in every graph format** (`graphify`, `json`, `dot`, `mermaid`, `html`). Turn them off with `--rationale none`.

## Exactly what makes a comment a note

A comment is a note when **all** of these hold. There is no other trigger.

1. **The comment starts with a marker word.** Look at the first word of the comment: after the opener (`//`, `///`, `{`, `(*`),
   after any run of `/`, `*` and `!`, after blanks, and after the DocInsight tags `<summary>`, `<remarks>` and `<para>`.
2. **The word is one of these nine markers**, in any case:

   | Class | Markers |
   |---|---|
   | `rationale` | `NOTE`, `WHY`, `RATIONALE`, `IMPORTANT`, `HACK`, `WARNING` |
   | `work` | `TODO`, `FIXME`, `BUG` |

3. **It is written the way a marker is written**: in ALL CAPITALS, or followed directly by `:` or `(`.
   `NOTE x y z`, `Note: x y z` and `note(alex): x y z` are notes. `Note that ...`, `why does ...` and `todo items ...` are not.
4. **Text follows it**: at least 3 characters after the marker, its `(owner)` group and its `:`. A bare `// TODO` is no note.

A comment is **never** a note when:

* the marker is not at its start (`{ some text` and, on the next line, `WHY: ...` is no note; each `//` or `///` line is its own
  comment, so a marker at the start of any such line counts; a `{ }` or `(* *)` comment is read at its opener only);
* it holds a review marker (`dl:ok`, `dl:bk`): the reasons of lint suppressions are not notes;
* it lies inside a `<!-- drag-lint:auto BEGIN -->` block (text drag-lint wrote itself);
* it is a stub that a tool writes: a Delphi To-Do item with the owner option `-oYADF` or the category option `-cMM`.

"Because ..." and other free text are **not** read: no exact rule tells rationale from prose, so a note must say what it is.

Examples:

| Comment | Note? |
|---|---|
| `// WHY: the cache is per database, not per process` | yes (WHY) |
| `x := 1; // HACK: the driver drops the first call` | yes (HACK) |
| `/// <para>WARNING: not thread-safe</para>` | yes (WARNING) |
| `{ TODO 2 -oAlex -cParser : wire it }` | yes (TODO) |
| `// Note that the list is sorted` | no: prose |
| `// todo items live elsewhere` | no: not capitals, no colon |
| `// NOTE:` | no: nothing follows |
| `{ text ... ` then `WHY: late }` | no: the marker does not open the comment |

The text of a note is the comment from the marker on, white space collapsed to single blanks, at most 600 characters. A long
`{ }` comment is one note.

**Continuation lines.** A note written with `//` goes on while the next lines are `//` lines (or `///` lines after a `///` note) that
start in the same column, carry text, and open with no marker of their own; each is appended to the text. A blank line, a code
line, a line that is a note of its own, an XML tag line (`</summary>`) or a trailing comment after code ends it. Three lines
`// WHY: the retry waits` / `// because the driver drops` / `// the first call` are one note whose `end_line` is the third.

TODO and FIXME notes are the same comments the lint rule `todo-comment` reports, with one known difference: a bare marker without text
(`// TODO`) is only a lint finding (a note needs 3 characters of text). DLTester `v220g15` pins the two lists equal, line for line, on a fixture.

## Which symbol a note explains

The index decided, when it read the file, what each comment belongs to:

| The comment is | The note hangs on |
|---|---|
| on its own line(s) directly above a declaration | that declaration |
| after code on a line | the symbol declared on that line, else the routine that holds the line |
| on its own line inside a routine body | that routine |
| anywhere else (between routines, in the file header) | the unit |

When that symbol is not a node of the graph (a local variable, a parameter, a constant, a field without `--members`, or
any symbol at `--level unit`), the note hangs on its nearest owner that is, else on the unit. In `dot`, `mermaid`, `json`
and `html` the nodes are units, so every note is drawn at its unit (`json` also names the symbol in `anchor`).

## Secrets are masked

Notes are read by people and by AI clients, so drag-lint replaces secret-looking text in a note by `***`:

* the value after `password`, `passwd`, `pwd`, `secret`, `token`, `api key`, `auth`, `authorization`, `credential`,
  `private key`, `access key` followed by `=` or `:`;
* the password in `scheme://user:password@host`;
* well known token shapes (AWS access key ids, GitHub tokens, Slack tokens, `sk-` keys, JWTs);
* hexadecimal strings of 32 or more characters.

Masking can be switched off for the whole run with `--no-rationale-mask`, or for good with the setting below. To keep one comment as written, put `DL:UNMASK` anywhere in it;
the token itself is dropped from the note. Masking is a safety net, not a guarantee: do not write secrets in comments.

## Turning it on and off

| Flag | Effect |
|---|---|
| `--rationale on` (default) | notes in every format |
| `--rationale none` | no notes; the output is the same as before notes existed |
| `--rationale-max <n>` | at most n notes (default 300; 0 = no cap); see "How many notes" |
| `--no-rationale-mask` | note text is written as it is in the source |

## The setting: masking on or off for good

`--no-rationale-mask` is a flag for one run. To keep note text as written in every run, set it in `drag-lint.json` (next to the engine) or in a project
`.drag-lint.json`:

```json
{ "settings": { "rationaleMask": false } }
```

`true` (the default) masks. A project file overrides the engine file key by key, like every other `settings` key. The flag `--no-rationale-mask`
turns masking off whatever the setting says. An unreadable file keeps masking on.

## How many notes: `--rationale-max`

A graph carries at most `--rationale-max <n>` notes, default **300**; `0` lifts the cap, a value that is not a whole number of 0 or more
ends with exit code 2. When notes are dropped, drag-lint says so on the error output, once:

```
rationale notes capped at 300 (--rationale-max): kept 300 of 1412, dropped 1112 (TODO 902, FIXME 140, NOTE 70)
```

The notes of the `rationale` class (NOTE, WHY, RATIONALE, IMPORTANT, HACK, WARNING) are kept first, then the `work` class (TODO, FIXME,
BUG); inside a class the first notes in file order. The kept notes stay in file and line order. For `dot`, `mermaid`, `json` and `html` only
notes of units the graph draws count toward the cap.

Why 300: drag-lint's own index has 76 notes (61 WHY, 14 NOTE, 1 WARNING), two application test projects 6 and 9 (all TODO or IMPORTANT), and the
`todo-comment` rule finds 83 TODO or FIXME comments in the largest legacy client we measured. 300 is about four times the largest count
measured, so a normal project loses nothing, while a legacy project with thousands of TODO comments still draws a readable graph.

## What it looks like

`graphify` (graphify's own node type, plus drag-lint fields):

```json
{"id":"src_core_foo_pas_rationale_l120","label":"WHY: the cache is per database, not per process","file_type":"rationale",
 "source_file":"src/core/Foo.pas","source_location":"L120","dl_kind":"rationale","dl_qname":"Foo.TCache.Fill",
 "dl_marker":"WHY","dl_marker_class":"rationale","dl_text":"WHY: the cache is per database, not per process","dl_anchor":"next-declaration"}
{"source":"src_core_foo_pas_rationale_l120","target":"src_core_foo_pas_tcache_fill","relation":"rationale_for","confidence":"EXTRACTED",
 "source_file":"src/core/Foo.pas","source_location":"L120","weight":1,"dl_confidence":"certain","dl_qname":"Foo.TCache.Fill"}
```

Every note link is EXTRACTED: the anchor is a fact of the index. The header counts them
(`graph.drag_lint.rationale` = `{"rationale":N,"work":N}`), and a graph without notes has neither the field nor the
`rationale_for` count.

`json`: `rationale_nodes` (`id`, `file`, `line`, `end_line`, `marker`, `class`, `text`, `anchor`) and `rationale_edges`
(`from` = the note, `to` = the unit, `anchor` = the qualified name of the symbol).

`dot`: a light-yellow `note` shape with a dotted line to the unit. `mermaid`: `noteN["..."]` with a dotted link.
`html`: a list of the notes below the graph data, with a "Show rationale" check box (pure CSS).

## Limits

* The marker must open the comment; "because" prose is not read.
* A note is one comment: a `//` comment of several lines gives one note per line that opens with a marker.
* Only files the index read have notes: a project index, not a library index.
* `dl:ok` reasons, DocInsight `<remarks>` text and Delphi `{ DONE }` items are not notes.
* The default cap is 300 notes (`--rationale-max`); a project with more has the rest dropped as described below.

See also: [Export Graph (DOT)](Export-Graph-DOT.md).
