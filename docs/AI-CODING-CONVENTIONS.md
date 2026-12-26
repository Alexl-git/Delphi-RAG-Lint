# Delphi coding conventions for an AI agent (drag-lint + YADF)

> **Give this file to your coding agent.** Paste it into `CLAUDE.md` /
> `AGENTS.md`, or point the agent at it. It exists so generated code passes
> `drag-lint lint-all` and `YADF` on the FIRST try, instead of generating a
> backlog of warnings someone has to clear afterwards.

Every rule below states the drag-lint rule id it satisfies, so the two can be
checked against each other. **If you change the linter's naming config, change
this file in the same commit** -- a convention doc that drifts from the rules it
claims to encode is worse than none, because the agent follows it confidently
and the linter disagrees.

The authoritative source is always the tool:

```
drag-lint rules --json          # every rule: severity, on or off by default, parameters
drag-lint rules                 # the same as text, by category
```

Many rules are **off by default** because they police a style or are right in too few cases. In this file they are marked
*(off)*: follow them when you write new code, but `lint-all` reports them only with `--enable <rule>` or in a profile.
(Compared with the catalog of 2.9.)

---

## 1. Naming

These map 1:1 onto the `naming` rule family and its configured parameters
(`class_prefix=T`, `interface_prefix=I`, `exception_prefix=E`, `pointer_prefix=P`, `field_prefix=F`,
`param_prefixes=p,A`, `method_case=PascalCase`, `local_case=PascalCase`, `const_case=PascalCase,UPPER_CASE`).

| Thing | Rule | Convention | Good | Bad |
|---|---|---|---|---|
| Class / record type | `type-name-prefix` | `T` prefix | `TQueryRule` | `QueryRule` |
| Interface type | `type-name-prefix` | `I` prefix | `ISymbolStore` | `SymbolStore` |
| Exception class | `type-name-prefix` | `E` prefix | `EPipeError` | `TPipeError` |
| Pointer type | `type-name-prefix` | `P` prefix | `PNodeRec` | `NodeRecPtr` |
| **Object field** | `field-name-prefix` | **`F` prefix**, PascalCase after | `FCount`, `FOwner` | `Count`, `fcount` |
| **Local variable** | `local-var-casing` | **PascalCase, NO `F`** | `Idx`, `NodeCount` | `nodeCount` |
| **Local variable** | `local-field-prefix` | **never wear `F`** | `Name` | `FName` (reads as a field) |
| Method / routine | `method-pascalcase` *(off)* | PascalCase | `ApplyDelta` | `applyDelta`, `apply_delta` |
| Constant | `const-casing` | PascalCase or `UPPER_CASE` | `MaxRows`, `AUTO_TOKEN` | `maxRows` |
| Parameter | `param-name-prefix` *(off)* | `p` or `A` prefix where the project uses one | `pDelta`, `ADelta` | `FDelta` |
| Unit | `unit-name-matches-file` | unit name = file base name | `unit DRagLint.Doc.Drift;` in `DRagLint.Doc.Drift.pas` | mismatch |

### The two that agents get wrong most often

**`F` belongs to object fields and nothing else.** A local named `FName` inside
a method compiles, but every reader parses it as a field of the class. That is
`local-field-prefix`. It is the single most valuable naming rule in the set,
because unlike casing it changes what a reader *believes* about the code.

**Single-letter loop counters are fine.** `for i := 0 to High(A)` is idiomatic
and `local-var-casing` deliberately **exempts 1-character names** -- do not
"fix" `i` to `I`. Two characters and up must be PascalCase (`fi` -> `Fi` is
wrong for a different reason: it invents an `F` prefix -- use `Idx`).

### Parameter prefixes are project-scoped

`param-name-prefix` is off by default and accepts `p` (`pDelta`) and `A` (`ADelta`); `Value`, `Source` and `Owner` need no
prefix. **Read the project before assuming:** its `drag-lint-lint.json` (`param_prefixes`), else the units around the one you
change. Do not introduce a prefix the project does not use. The parameters of an event handler or an override keep the names
of the declaration they follow. A parameter with `F` is wrong everywhere: `F` belongs to fields.
---

## 2. Documentation (CDD)

Required on every **public/published** type, method and interface. Private
helpers only when an invariant, ownership rule or thread-safety constraint is
non-obvious. Format is **DocInsight** (`///` triple-slash XML), NOT Doxygen.

```pascal
/// <summary>Streams pending row deltas into the target memtable.</summary>
/// <param name="ADelta">Accumulated change set; must not be nil. Caller owns it.</param>
/// <returns>Number of rows applied.</returns>
/// <exception cref="EPipeError">Raised if the pipe closes mid-write.</exception>
/// <remarks>Not thread-safe; call from the owning thread only.</remarks>
function ApplyDelta(const ADelta: IDeltaSet): Integer;
```

Rules that police this: `missing-doc` *(off)*, `doc-drift`, `doc-param-no-description`,
`doc-param-not-in-signature`.

Three things the engine has opinions about:

- **A constructor gets no `<returns>`.** It has no return type, so the engine
  emits none and the linter does not ask for one. It writes a `constructor`
  marker into the managed facts block instead; `doc-drift` reports a
  constructor whose block does not have it, and `document` adds it.
- **Never hand-edit inside `<!-- drag-lint:auto BEGIN -->` / `END`.** That block
  is regenerated on every `document` run; your edit is destroyed. Write prose
  *outside* the fence -- it is preserved verbatim.
- **`<exception cref>` is only graded on a routine that HAS a body.** Documenting
  what implementors must raise on an interface method is correct and expected.

---

## 3. Formatting -- YADF

drag-lint checks *semantics*; **YADF** owns *layout*. Do not hand-format to
guess YADF's output -- write reasonable code and let YADF normalise it. Running
both is the point: a file that satisfies drag-lint and YADF needs no style
review at all.

Non-negotiables YADF will not fix for you, because they are file-level:

- **Strict 7-bit ASCII.** No UTF-8, no BOM, no smart quotes, no em-dashes in
  source. Use `--` in comments.
- **CRLF line endings.** A scripted or regex-based edit that writes LF silently
  converts the whole file. Check the bytes after such an edit.
- Provide **complete units** (interface + implementation), not fragments.

---

## 4. Resource and error handling

The rules with the highest real-bug yield. Generated code should satisfy these
by construction:

| Rule | What it wants |
|---|---|
| `object-leak` *(off)*, `create-inside-try` | `try-finally` around every manual `Create`, with the `Create` **outside** the `try` |
| `try-except-swallowed`, `bare-except`, `empty-except` | Never swallow. Catch the class you can handle (`on E: EPipeError do`), and re-raise or log. An `except` with an empty body is always a defect |
| `double-free`, `unprotected-object-free` | Free once, in a `finally` |
| `raise-bare-exception` | `raise EMyThing.Create('why')`, never the root class `Exception`: a caller cannot catch it selectively |
| `function-result-not-set`, `out-param-not-set` *(off)* | Assign `Result` (and every `out`) on **every** path |
| `dataset-open-without-close` | Pair `Open` with `Close`, normally in `try-finally` |
| `missing-inherited-ctor` | Call `inherited Create` |

Prefer the RTL / Spring4D / DevExpress / FireDAC facility over hand-rolled code;
Spring4D-managed lifetimes need no `try-finally`.

---

## 5. Verify before you claim done

```
drag-lint index --project <App.dproj>       # the index must match the disk FIRST
drag-lint lint <changed unit>               # one unit per call
drag-lint lint-all --db <db>                # the rules that need the whole project
yadf <changed files>
```

Run both lint commands: rules such as `unused-public-symbol` or `circular-uses` exist only in `lint-all`. For new code add
`--enable magic-literal,multiple-statements-per-line`; they are off only because old code has too many of them.
`drag-lint resolve-dbs --project <App.dproj>` prints the `<db>` of a project. Never index a folder into the database of a
project: it would then hold files that the project does not compile. The settings file `drag-lint-lint.json` is found by
itself (beside the project or above the unit).

**Reindex before linting.** A stale index makes the linter report on code that
no longer exists -- and, worse, makes a doc pass compute facts from stale data.
The `relint` skill automates the whole loop; see `docs/AI-USAGE.md`.

**A finding is not automatically a defect.** Some are the rule being wrong. Do not contort the code to silence one. When you
have read the line and it is right as it is, record that on the line, with the reason:

```
drag-lint allow <unit> --fix-line <N> --fix-rule <id> --reason "<why this line is right>" --apply
```

This writes `// dl:ok <rule>@<hash> -- <reason>`. The hash belongs to the text of the line: change the line and
`review-marker-stale` asks for a new look; when the finding is gone, `review-marker-unused` asks to remove the marker. Do not
type the hash yourself. For a whole unit or project use `drag-lint rules disable --rule <id> --scope unit|project
--reason "<why>"`, or `disabled` and `exclude_paths` in `drag-lint-lint.json`.
