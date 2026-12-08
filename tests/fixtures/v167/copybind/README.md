# v167\copybind -- generic element types through a COND-SEL project copy (1.67, COPYBIND-167)

Read by `tests\autotest\run_v167_COPYBIND.ps1`.

| file | what |
|---|---|
| `lib\System.Generics.Collections.pas` | library-like unit named like the RTL one: `TList<T>` / `TObjectList<T>` (default `Items[Index]: T`), `TDictionary<TKey, TValue>` (default `Items[Key]: TValue`); `{$IFDEF PROJ_G} GOnly` makes the project build differ from the library build |
| `lib\System.Classes.pas` | the NON-generic `TList` (default `Items[Index]: Pointer`), also `{$IFDEF PROJ_G}`: with it the project holds two TList types, as YADF does since 1.67 copies both RTL units |
| `GMain.pas` | markers G1..G4: `AToks[0].Kind` (alias `TTokList = TList<TTok>`, the YADF shape), `ADirect[1].Kind` (`TList<TTok>`), `AObjs[2].Size` (`TObjectList<TItem>`), `AMap['a'].Kind` (`TDictionary<string, TTok>`); C1 `ADirect.GOnly` (a member only the project build declares) |
| `GInit.pas` / `GInit2.pas` | initialization sections calling `GClassesOnly` (a System.Classes routine) and `GItems.GOnly`, both declared only under `PROJ_G`: init_deps `'?'` through the library, rows naming the copy units with copies on (read by run_reparse_acceptance_selftest.ps1 section H) |
| `ProjG.dproj` / `.dpr` | Win32 Debug, defines `PROJ_G`, `DCC_UnitSearchPath=lib`; uses GMain, GInit, GInit2 |
| `ProjH.dproj` / `.dpr` | the control: the two lib units listed WITH an in-path, i.e. the project's OWN units (never a copy) |

The runner makes `lib\` a library root (DRAGLINT_TEST_BDS_REGISTRY), builds a private library index over it, and
indexes ProjG twice: settings.conditionalCopies `off` (the control: the library answers) and `auto` (the copies);
ProjH runs with no library root.