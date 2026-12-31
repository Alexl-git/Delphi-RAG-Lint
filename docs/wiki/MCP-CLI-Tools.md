# MCP tools that answer like the command line

Eight MCP tools are a command-line verb offered to an AI client: the same options, the same JSON.
They cover the questions an assistant otherwise answers by searching source files or, worse, by
opening the index file. The index file's layout changes between versions; the tools and the command
line are the supported ways to read it.

| Tool | Question | Arguments (required in bold) | Command line |
|---|---|---|---|
| `find_unit` | Which unit do I add to `uses` for X? | **`name`**, **`in`**, `place` | `find-unit` |
| `search_text` | Where does this message, caption or SQL text come from? | **`text`**, `any_order`, `substring`, `source`, `kind`, `place`, `limit` | `query --text` |
| `outline` | What does this file contain? | **`in`**, `kind`, `no_locals`, `limit` | `outline` |
| `get_unit_usage` | Who uses unit U? What does this file use of it? | **`unit`**, `in`, `limit` | `query unit-usage` |
| `find_callees` | What does X call? | **`qname`** or **`name`**, `calls_only`, `limit` | `find-callees` |
| `index_status` | Is the index up to date? | none | `info` |
| `reindex` | Bring the index up to date | **`project`**, `dry_run` | `index --project` |
| `change_signature` | What must change to add, remove or reorder a parameter? (plan only) | **`name`**, `add` or `remove` or `order`, `position`, `keep_default` | `change-signature --plan` |
| `datamodule_split_plan` | How would this data module split into smaller ones? (plan only, 2.1) | **`name`**, `threshold` (a string, 0 to 1) | `datamodule split --plan` |

## Read-only analysis tools (2.7)

| Tool | Question | Arguments (required in bold) | Command line |
|---|---|---|---|
| `uses_audit` | Which `uses` entries of this file can move or go? (candidates) | **`in`** | `uses-audit --format json` |
| `unit_cycles` | Which units use each other in a circle? | none | `cycles --format json` |
| `call_tree` | Who calls X, and who calls those? Or what does X call? | **`qname`**, `direction` (default `callees`), `depth`, `calls_only` | `callgraph --json` |
| `type_ancestors` | What does type T descend from or implement? | **`name`** | `query ancestors --json` |
| `helpers_of` | Which helpers extend type T? | **`name`** | `helpers-of --json` |
| `border_links` | Which program handles the command this one sends? | **`group`**, `qname`, `name`, `only` | `query border-links --json` |
| `happens_before` | Has A happened before B on every execution? | `a` and `b`, or `preset` | `happens-before --json` |
| `repair_order` | There are many lint findings: where do I start? | none; pass `findings` (a saved `lint-all --json` file) on a large project | `metrics --repair-order --json` |
| `find_deadcode` | What does nothing in this index use? (candidates) | `kind`, `include_private` | `find-deadcode --json` |
| `metrics` | How large and how complex is this project, unit, class or routine? | `level`, `in`, `halstead` | `metrics --json` |
| `run_order` | What does this program run before its window is there, or after it is closed? Which threads does nobody wait for? | **`side`** (`start` or `end`), **`project`**, `platform`, `config`, `define`, `depth`, `own`; needs no index | `run-order --json` |

## Plan-only refactoring tools

Eight more tools show what a refactoring would change and never change it. Each runs its verb with `--preview-json` and returns one `refactor-preview/1` document: the files and unified hunks, `apply_cmd` (the command line that applies it, to be run by the user), or `refused` with a named code. They take no `apply`, `plan` or `project` argument: passing one is refused with `-32602`, and no source file is written.

| Tool | Question | Arguments (required in bold) | Command line |
|---|---|---|---|
| `safe_delete` | Preview (never apply) deleting a symbol that has zero references | **`name`** | `safe-delete` |
| `extract_method` | Preview pulling a statement run into a new method | **`in`**, **`from_line`**, **`to_line`**, **`name`** | `extract-method` |
| `extract_interface` | Preview an interface extracted from a class | **`class`** or **`classes`**, `members`, `name`, `reparent_interfaced`, `reparent_norefcount`, `retype_consumer`, `own_unit` | `extract-interface` |
| `lazy_init` | Preview lazy initialisation of the fields of a unit | **`unit`** or **`all`**, `name`, `defer` | `lazy-init` |
| `narrow_param` | Preview narrowing a parameter type | **`routine`** or **`all`**, `param`, `show_bound` | `narrow-param` |
| `unwith` | Preview removing with blocks | `in`, `line` | `unwith` |
| `create_enum_helper` | Preview a record helper for an enum | **`qname`**, `methods`, `tostring` | `create-enum-helper` |
| `move_member` | Preview moving a routine, constant or type to another unit, or a class member to another class | **`name`**, `to_unit` or `to_class`, `via`, `widen_visibility` | `move-member` |
| `create_overload` | Preview an overload of a routine whose body calls the original | **`name`**, **`signature`**, `body_args` | `create-overload` |

`extract_interface` passes `classes` (a comma list of several source classes, instead of `class`; needs `name`) as `--class TA,TB` and `own_unit` (the name of a new unit to hold the interface) as `--own-unit <UnitName>`; see [extract-interface](extract-interface). `class` and `classes` together are refused.
| `datamodule_split_preview` | What would moving one part of this data module into a new module change? (plan only, 2.2) | **`name`**, **`part`**, **`project`**, `threshold` (a string, 0 to 1) | `datamodule split --part N --preview-json` |
| `lsp_stats` | Where does DL bind less than DelphiLSP, and where do they disagree? (read-only, 2.3) | `facts`, `examples`, `trend` | `lsp-stats --no-record` |

Every tool except those that need no index (`extract_method`, `border_links`, `run_order`) also takes `db`, the index to ask instead of the served one. `find_unit` with `db` still asks
the served library indexes, because the unit that declares a symbol is often a library unit.

## The answer
The first text item is the verb's JSON (for `reindex`, the end of the run's log). A second item, when
present, is what the verb says beside its answer: files changed since the index was built, the symbol's
unit is already used, rows were left out.

* An array holds at most `limit` rows (default 100, at most 500) and about 100,000 characters.
* An object (`call_tree`, `metrics`, `happens_before` ...) over that size keeps every member; its longest lists lose their
  last entries, and the second item says how many each list kept. A total in the document stays the real total. Ask
  narrower for the rest, for example `metrics` with `level` and `in`.
* Nothing found is an empty array, with the reason in the second item.
* A missing, unknown or wrongly typed argument is refused with error `-32602` and the reason. A double quote
  in a value must be one of a pair around words (`Press "Save all" before`); any other one is refused, because it
  could end the argument on the command line.

## Reading and writing
Seventeen of the tools only read (`lsp_stats` runs `lsp-stats --no-record`, so it stores no trend row); `datamodule_split_plan` and `datamodule_split_preview` propose a split and write nothing. `find_unit` returns the edit and never applies it. `reindex` writes the index
and never a source file. It runs only when called, parses only the files that changed, and refuses:

* an index that belongs to another project, or that is not a project index;
* an index that does not exist yet or needs a full rebuild, which can take long: the answer names the
  command to run instead.

Typical use: `index_status` says `files-changed`, call `reindex` with the `.dproj`, ask again.

## Which read verb has which tool

| Verb | Tool |
|---|---|
| `query --name`, `query --qname` | `find_symbol` |
| `query find-callers` | `find_callers` |
| `usages` | `find_usages` |
| `query find --doc-tag`, `--no-docs` | `find_by_doc_tag`, `find_undocumented` |
| `hover` (the doc part) | `get_symbol_doc` |
| `impact`, `call-path`, `implementors`, `wiring`, `surface`, `slice`, `context`, `typeat` | `get_impact`, `shortest_path`, `get_implementors`, `get_wiring`, `get_surface`, `get_slice`, `get_context_bundle`, `get_type_at_position` |
| `exception-facts`, `check-init` | `get_exception_facts`, `check_init` |
| `lint <path>`, `check-ast` | `lint`, `run_ast_checks` |
| `find-unit`, `query --text`, `outline`, `query unit-usage`, `find-callees`, `info` | the tools of this page |
| `query --name-like`, `--concept`, `ancestors`, `descendants`, `type-usage`, `regions`, `ask`, `callgraph`, `reverse-calltree`, `cycles`, `uses-audit`, `find-deadcode`, `lint-all`, `explain`, `rules`, `schema`, `sql`, `resolve-dbs` and the report verbs | command line only |

## Related
[Register the MCP server](Register-MCP-Server), [MCP get_neighbors](MCP-Get-Neighbors), [MCP shortest_path](MCP-Shortest-Path).
