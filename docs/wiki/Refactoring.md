# Refactoring overview

Every refactoring drag-lint has, on one page: what it does, where it is in the IDE, which command-line verb and MCP tool reach it, and what it refuses. Each one is computed from the index by plain Delphi code, no AI, and each one shows its edit before anything is written.

## How they all work

* **One dialog.** In the IDE every refactoring opens the same dialog: its fields at the top, a **Preview** button, the files and hunks the refactoring would write (or the refusal, with its code), and **Apply**. Apply stays off until a preview of the current field values succeeded; change a field and it goes off again.
* **Preview first.** On the command line the default is a dry run (`--plan`, or no `--apply`). `--preview-json` prints the same preview as one `refactor-preview/1` document: files, hunks, and `apply_cmd`, the command line that applies exactly that preview.
* **Apply through the compile gate.** `--apply --project <X.dproj>` builds the project before and after the write; an edit that does not compile is rolled back and the project is left unchanged (exit 1). The IDE passes the active project, so its Apply always goes through the gate. A `.BCK<n>` backup is kept unless `--no-backup` is given (the dialog has a box for it).
* **Refusals.** When drag-lint cannot prove an edit keeps the code's meaning it refuses with a stable code and a sentence that names the file and line, and writes nothing. CLI: `REFUSED (<code>)` and exit 2. IDE: the refusal replaces the preview and Apply stays off.
* **Save first.** The IDE never saves for you. If a file the refactoring would change has unsaved edits, Apply says so and writes nothing; save and Apply again. After Apply the editor reloads the changed files.
* **An index is required.** The project must be indexed (`drag-lint index --project <X.dproj>`; the plugin keeps it current). A file changed since it was indexed is refused as `stale-file`: reindex and run again.

## The table, in menu order

Menu items are under **drag-lint > Refactor** and, for the ones that need a symbol or a selection, in the drag-lint submenu of the editor's right-click menu.

| Refactoring | Menu item | Command line | MCP tool | What it does |
|---|---|---|---|---|
| [Rename](Rename-Symbol.md) | Rename Symbol... (Ctrl+Alt+R) | `rename --kind symbol` | `rename_symbol` (writes unless `dry_run` is true) | Renames a symbol and every proven reference across the project, including text `.dfm` event bindings |
| [Change Signature](change-signature.md) | Change Signature... | `change-signature` | `change_signature` | Adds, removes or reorders a parameter in the declaration, the implementation and every call site |
| [Create Overload](create-overload.md) | Create Overload... | `create-overload` | `create_overload` | Adds an overload with a shorter or different parameter list whose body calls the original |
| [Move Member](move-member.md) | Move Member... | `move-member` | `move_member` | Moves a unit-level routine, constant or type to another unit and fixes every `uses` clause |
| [Safe Delete](safe-delete.md) | Safe Delete Symbol... | `safe-delete` | `safe_delete` | Deletes a symbol only when nothing references it |
| [Extract Method](extract-method.md) | Extract Method (selection)... (Ctrl+Alt+M) | `extract-method` | `extract_method` | Turns a run of statements into a new routine and a call |
| [Extract Constant](v152-extract-constant.md) | Extract Constant (literal at cursor)... | `lint --fix --fix-rule extract-constant` | none | Replaces every equal literal of a unit with a named constant |
| [Extract Interface](extract-interface.md) | Extract Interface... | `extract-interface` | `extract_interface` | Declares an interface from the members of one class, or the common members of several, and adds it to each class |
| [Extract Superclass](extract-superclass.md) | Extract Superclass... | `extract-superclass` | `extract_superclass` | Pulls members of a class up into a new base class of the same unit |
| [Convert Field to Property](Quick-Fix-Convert-Public-Field-to-Property-at-Cursor.md) | Convert Public Field to Property at Cursor | none (IDE only) | none | Replaces a public field by a private field and a property |
| [Enum Record Helper](create-enum-helper.md) | Enum Record Helper (symbol)... | `create-enum-helper` | `create_enum_helper` | Generates a record helper for an enum with ToString, FromString and the byte and integer conversions |
| [Lazy Initialization](lazy-init.md) | Lazy Initialization... | `lazy-init` | `lazy_init` | Moves the work of an `initialization` section into a routine called on first use |
| [Narrow Parameter Type](narrow-param.md) | Narrow Parameter Type... | `narrow-param` | `narrow_param` | Changes a parameter's type to the most general ancestor that still has every member the body uses |
| [Remove with Statement](unwith.md) | Remove with Statement... | `unwith` | `unwith` | Rewrites a `with` block into explicit prefixes |

The menu order is fixed: Rename, Change Signature, Create Overload, Move Member and Safe Delete first, then the extractions and conversions, then Helpers of Type and Allow a Finding on This Line, which are not refactorings.

## Preview and apply, per refactoring

| Refactoring | Preview shows | Apply writes |
|---|---|---|
| Rename | every file and line the rename touches, and each undecided occurrence | all files, through the compile gate with `--project`; text `.dfm` bindings too |
| Change Signature | the new signature, then one hunk per declaration and call site | declaration, implementation and call sites in one step |
| Create Overload | the new declaration, its implementation and the `overload;` added to the original | the two edits, through the gate |
| Move Member | the declaration leaving, the body arriving, every `uses` change | all of it, as one atomic group |
| Safe Delete | the lines to delete, or how many references remain | the deletion, through the gate |
| Extract Method | the new routine and the replacing call | both, through the gate |
| Extract Constant | the inserted `const` block and every replaced position | all replacements; a behaviour-changing fix, so review it first |
| Extract Interface | the interface text and each class's new heritage | the interface (and an own unit with `--own-unit`) |
| Extract Superclass | the new base class, the moved members, the changed class head | the file, through the gate |
| Convert Field to Property | one hunk: the field line and its replacement | the editor buffer only (one undo step); it is IDE only and writes no file |
| Enum Record Helper | the helper declaration and implementation | the file, through the gate |
| Lazy Initialization | the statements moved out of `initialization` and the new routine | the file, through the gate |
| Narrow Parameter Type | the old and new type of each parameter, or the refusal per parameter | the parameter types, through the gate |
| Remove with Statement | each name that gets a prefix and what it binds to today | the rewritten block, then a build and a re-index that must prove the same bindings |

## The refusals you will meet most

Every page above lists its full set. The common ones:

| Code or message | Meaning | Refactorings |
|---|---|---|
| `stale-file` | the file changed after it was indexed; reindex | all |
| `outside-roots` | the edit would land outside the project's folders | all |
| `no-library` | the proof needs the platform library database (`--library-db`) | Rename |
| `ambiguous-caller`, `ambiguous-call`, `ambiguous-reference` | a reference of that name is unresolved, so it may be a call that would be left behind | Change Signature, Create Overload, Move Member |
| (hint line under the three `ambiguous-*` codes) | 2.5: when the project index was built WITHOUT the platform library (schema_meta `external_stores` empty), the refusal ends with `hint: re-index with the platform library: drag-lint index --project <dproj> --library-db <library db>` (text, the `hint` field of `--json`, and the `--preview-json` reason the plugin shows); an index built with the library carries none | Change Signature, Create Overload, Move Member |
| `override-family`, `interface-method`, `published-method`, `dfm-handler` | the routine is a contract with a base class, an interface or a form | Change Signature, Create Overload |
| `param-read` | a parameter to remove is read by the body | Change Signature |
| `name-taken`, `name-clash`, `overload-collision` | the new name or signature already exists in that scope | Rename, Extract, Move Member, Create Overload |
| `uses-cycle` | a `uses` entry the move adds would close an interface cycle | Move Member |
| `type-with-methods` | a type whose methods have bodies moves in a later slice | Move Member |
| `no-iinterface` | nothing in the class chain implements `IInterface` | Extract Interface |
| `unresolved-ancestor` | an ancestor is in no index, so what it declares is unknown | Narrow Parameter Type, With removal |
| `rebind-after` | the rewrite compiled but a name binds to something else afterwards; rolled back | Remove with Statement |
| "values escape the selection" | more than one value leaves the selected lines | Extract Method |

## From an AI assistant

The MCP tools in the table show what a refactoring would change as one `refactor-preview/1` document and never write; they are listed in [MCP tools of the command line](MCP-CLI-Tools.md). The assistant hands the user `apply_cmd`, or the user presses Apply in the IDE; the IDE and the command line write the same bytes.

## Backup copies

Every verb that rewrites a file with `--apply` keeps the old file beside it, unless you give `--no-backup`. It never writes over a backup that is
there (2.11): that one can be the only copy you have of an earlier state.

| Backup | Holds |
|---|---|
| `Unit1.pas.bak` | the file before the first change |
| `Unit1.pas.2.bak` | the file before the second change |
| `Unit1.pas.3.bak` | and so on |

* The highest number is the newest copy. To take the last change back, copy that file over `Unit1.pas`.
* When the copy is not the plain `.bak`, a line on stderr names it: `drag-lint: note: the backup of Unit1.pas is Unit1.pas.2.bak; the older backups are kept`.
* If the newest backup already holds the same bytes as the file, no second copy is made.
* A backup you deleted is not replaced by a newer one: the next number is always one higher than the highest one there.
* All names end in `.bak`, so one filter in your version control system, or one search, finds all of them. drag-lint does not delete them.

This holds for every refactoring, `lint --fix`, `document`, `doc-forget`, `uses-fix`, `reconcile-project` and the change of an old settings file.
Verbs with copies of their own: `lint --fix --apply` and the converter keep `.BCK<n>` while they build, `form-realign` and `form-remove-container` have journals of their own
and `--undo`, and `mcp-config` writes `.bak-<date-time>`.
## Limits

* Move Member moves one unit-level routine, constant or type; a class member or a type with method bodies is refused for now.
* Extract Superclass takes a base class in the same unit; generic and nested classes are refused.
* Extract Interface retypes no consumer unless `--retype-consumer` is given, and only for one class.
* Convert Field to Property has no command-line verb and no MCP tool.
* Extract Constant has no MCP tool.
