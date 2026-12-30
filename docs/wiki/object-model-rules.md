# Object-model lint rules (OO, 1.51)

Ten rules that read one file's parse tree; none needs the index. Run them with `drag-lint lint <file>` or
`drag-lint lint-all --db <project.sqlite> --rule <id>`. A rule that ships OFF is switched on with `--rule <id>`
or `"enabled"` in the config.

| Rule | Default | Reports |
|---|---|---|
| `equals-without-gethashcode` | ON | A class overrides `Equals(Obj)` but not `GetHashCode`, or the reverse |
| `event-call-without-assigned` | OFF | A method calls an event field (or the property reading it) with no `Assigned` / `<> nil` test of it in the same routine; event types are `T*Event`, `T*Notify`, `T*Callback`, `T*Handler`, `T*Proc` or a procedural type of the file |
| `duplicate-interface-guid` | ON | Two interfaces of one file carry the same GUID (case-insensitive); a dispinterface sharing the GUID of its dual interface is exempt. Cross-unit duplicates are not checked yet |
| `dll-export-unsafe` | ON | A routine listed in `exports` has no stdcall / cdecl / safecall / winapi / pascal convention |
| `money-as-float` | ON | A field, variable, parameter or property whose name has a money word (price, preis, betrag, amount, cost ...) typed Double / Single / Extended / Real; `Amount` alone counts only in a unit that names money elsewhere, too (since 2.12); names with percent, rate, factor, count ... are exempt |
| `default-parameter` | ON | A parameter with a default value (style) |
| `trivial-accessor` | ON | A getter that only returns a field, a setter that only assigns one, named by a property of the same class (non-virtual) |
| `unneeded-forward-declaration` | OFF since 2.9 | `TFoo = class;` / `interface;` whose full declaration follows in the same type block with no mention of the name between them; since 2.8 also `forward` at a routine, see [[rtl-result-discarded]] |
| `legacy-tlist` | OFF | Items of a non-generic `TList` / `TObjectList` read through `T(L[i])`, `T(L.Items[i])`, `T(L.First)` or `as T`; one finding per list and unit with the number of casts (2.11) |
| `legacy-stack-queue` | OFF | `T(S.Pop)` / `Peek` / `Extract` on a non-generic stack or queue |

`noreturn-returns` is not added: the compiler already reports W1080 for a noreturn routine that can return.