# Memory and string-pointer lint rules (MEM, 1.51)

Eight new rules and one widened rule that read one file's parse tree. Declared types come from the
source; record and interface types declared in another unit are looked up in the project / library
index when one is open (`lint --db`, `lint-all`). Every question that cannot be answered completely
stays silent. Run them with `drag-lint lint <file>` or `drag-lint lint-all --db <project.sqlite> --rule <id>`.

| Rule | Default | Reports |
|---|---|---|
| `char-to-pchar` | ON | `PChar(C)` / `PWideChar(W)` / `PAnsiChar(A)` on a variable declared `Char` / `WideChar` / `AnsiChar`, or on one character of a string, `PChar(S[1])` (2.7): the character code becomes the address. dcc reports nothing for it |
| `first-char-address` | OFF since 2.9 | `@S[1]` / `@S[Low(S)]` on a long string (fails for an empty string). ShortString and static arrays are exempt |
| `pchar-of-temporary` | ON | `PChar` of a concatenation with a literal or of a string-function result (IntToStr, Format, ExtractFilePath ...) that is STORED by an assignment or POSTED (PostMessage family). Passed straight to a synchronous call it is silent |
| `createprocess-readonly-commandline` | ON | The command-line argument of CreateProcess(W) / ..AsUser / ..WithTokenW / ..WithLogonW may be read-only: a literal, a const, `'lit' + X`, a by-value / const string parameter, or a local last assigned one of those without `UniqueString`. The Ansi version is exempt |
| `managed-type-raw-memory` | OFF since 2.9 | FillChar / ZeroMemory / FillMemory / Move / CopyMemory / GetMem / FreeMem / ReallocMem on a variable or pointee whose type holds strings, interfaces, variants or dynamic arrays (records and static arrays followed). Silent when the routine calls Initialize / Finalize on it, for methods of the same name (TFile.Move), and for `FillChar(V, SizeOf(V))` over a directly managed V (`wrong-size-memory-op` reports that). Since 2.8 also silent on an open array parameter, on `New` followed by `FillChar`, and on a GetMem block whose managed fields the routine sets by hand |
| `raw-memory-leak` | OFF since 2.9 | A local receives memory from GetMem / New / AllocMem / GetMemory / StrAlloc / StrNew and is never released (FreeMem, Dispose, StrDispose, ReallocMem(P, 0), a routine named free / release / close ...) nor handed on (assigned elsewhere, returned, passed to Add / Insert / Create / Set.. ...) |
| `handle-leak` | ON | The same for handles: CreateFile, CreateEvent / Mutex / Semaphore, OpenProcess, CreateFileMapping, LoadLibrary, GetDC, CreateCompatibleDC, GDI objects, OpenSCManager, FindFirstFile, RegOpenKeyEx(.., K), FindFirst(.., SR) against their release call. Silent when an anonymous method hands the handle to a routine (2.9): that one may close it |
| `char-count-as-bytes` | ON | `Length(S)` (+/- n) of a UTF-16 string or `StrLen(P)` of a PChar as the byte count of Move / CopyMemory / CompareMem / FillChar / ReadBuffer / WriteBuffer / Read / Write / BlockRead / ReadFile / WriteFile / GetMem(PChar) whose buffer is S / P. Split from `wrong-size-memory-op`: own label, no autofix (the host's fix is capture-bound); the host keeps its exact shapes |
| `unsafe-string-api` (widened) | OFF since 2.8 (host) | Also an `xxxA` Windows API fed `PAnsiChar(AnsiString(S))` of a UTF-16 S: characters outside the code page become `?` |

No autofix: every edit would change behaviour in the defect case (the message carries the fix).
