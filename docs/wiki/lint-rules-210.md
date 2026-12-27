# Lint rules new in 2.1: last error, HRESULT, evaluation order, lost objects

Seven rules. `drag-lint explain <rule-id>` shows the same facts for one of them; `--disable <id>` or the lint config switches
one off. None of them repeats a message of the Delphi compiler.

```
drag-lint lint <unit.pas> --db <project.sqlite> --rule <id>
drag-lint lint-all --db <project.sqlite> --rule <id>
```

| rule | category | severity | default | fix | needs `--db` | labels |
|---|---|---|---|---|---|---|
| `getlasterror-after-other-call` | bug-patterns | warning | ON | no | for calls to project routines | ERR30-C |
| `hresult-tested-wrongly` | bug-patterns | warning | ON | no | for variables and project functions | CWE-253 |
| `evaluation-order-dependence` | bug-patterns | warning | ON | no | yes | CWE-758, EXP30-C |
| `new-object-read-and-dropped` | resource-lifetime | warning | ON | no | yes | CWE-401, MEM31-C |
| `recursive-delete-of-root-folder` | bug-patterns | error | ON | no | no | CWE-73 |
| `regex-created-in-loop` | refactoring | hint | ON | no | no | - |
| `not-implemented-stub` | bug-patterns | hint | OFF since 2.9 | no | no | - |

## getlasterror-after-other-call

Every Win32 call can replace the code `GetLastError` returns, so it has to be read directly after the call that failed.

```pascal
if not CreateProcess(...) then
begin
  CloseHandle(Pipe);
  RaiseLastOSError;        // reported: may be the code of CloseHandle
end;
```

Write `Code := GetLastError;` as the first statement of the branch and raise with `RaiseLastOSError(Code)`. The rule also
follows a result kept in a variable (`Ok := SetEvent(H); CloseHandle(F); if not Ok then RaiseLastOSError`). A call counts as
"in between" when it is a Win32 call whose result is dropped, an RTL call known to make Win32 calls (`ShowMessage`,
`Writeln`, `FileExists`), or a project routine the index does not prove free of effects. Silent: an unresolved method such as
`Obj.Free`, the success branch, a path with an inner `if` or loop that makes calls, and Win32 functions that are not on the
rule's list.

## hresult-tested-wrongly

* `Boolean(Hr)`, `LongBool(Hr)`, `BOOL(Hr)`: `S_OK` is 0, so success reads as False. Use `Succeeded(Hr)`.
* `Failed(GetLastError)`: a Win32 error code is never negative, so this is always False. Use `HResultFromWin32`.
* `CoInitialize(nil) <> S_OK`: a second call on the same thread succeeds with `S_FALSE`. Use `Failed(...)`. The same holds
  for `CoInitializeEx` and `OleInitialize`. A routine that names `S_FALSE` or `RPC_E_CHANGED_MODE` is not reported.

Other comparisons with `S_OK` are not reported, because `S_FALSE` is often a separate answer (`IEnumXXX.Next`).

## evaluation-order-dependence

Delphi does not promise the order in which the operands of an operator, the arguments of a call or the elements of an array
constructor are evaluated. The rule reports two parts of one expression when one changes what the other uses:

```pascal
Total := Bump(Index) + Index;                    // Bump has a var parameter and writes it
Text  := Format('%d %d', [Bag.Next, Bag.Next]);  // Next changes a field it also reads
Diff  := Stack.Pop - Stack.Pop;
```

Put the call in a statement of its own. The change must be proven by the effect facts of the index. Silent: parts separated
by `and` / `or` or by `if .. then .. else ..`, a variable passed on as `var` / `out`, `SizeOf(X)`, `@X`, a field filled once on
first use, two different objects, and the same call twice under an operator that gives one result either way (`Next + Next`
on numbers).

## new-object-read-and-dropped

A property getter or function that builds a new object on every call, used as if it returned a kept one:

```pascal
function TBag.GetNames: TStringList;
begin
  Result := TStringList.Create;
end;

Bag.Names.Add('x');    // reported: this list is lost, and the next read of Names is empty
```

Keep the object in a variable and free it, or let the getter return one object the class owns. Silent: interfaces, records,
reference-counted classes and threads, a routine that gives the object a second holder (it passes the object to a call such
as `FItems.Add(Result)`, stores it outside its locals, or hands `Self` or a component owner to the constructor), and a use
that frees the object or returns another object (a fluent chain).

## recursive-delete-of-root-folder

`TDirectory.Delete(P, True)` or `DelTree(P)` where `P` is a shared folder itself: `TPath.GetTempPath` and the other `TPath`
roots, the current folder, `ExtractFilePath(ParamStr(0))`, `GetEnvironmentVariable('TEMP')`, `'C:\'`, a Windows folder, or a
local variable assigned once with one of them. A subfolder (`TPath.Combine(TPath.GetTempPath, 'app')`) is not reported.

## regex-created-in-loop

`TRegEx.Create(P)` and the static `TRegEx.IsMatch`, `Match`, `Matches`, `Replace` and `Split` compile the pattern on every
call; the RTL keeps no cache. Reported inside a loop when the pattern is built from literals, constants and variables the loop
does not write. Create one `TRegEx` before the loop. The collection of a `for .. in` and code in an anonymous method are not
reported.

## not-implemented-stub

A routine whose whole body raises "not implemented": the message says so, or the class is `ENotImplemented...`. Silent for
virtual methods, for "not supported" (a decision, not unfinished work), for a helper named `...NotImplemented`,
and for a raise in one branch of a longer body.
