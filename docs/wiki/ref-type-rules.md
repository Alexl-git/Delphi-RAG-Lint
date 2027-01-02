# Lint rules on the static type of a reference (`ref_types`)

Rules that read index fact F1, the `ref_types` table: the static type of a reference, written by the
resolve pass. They run in `lint-all` and `lint-project`, and for one file in `lint <file> --db` when
the rule ships ON. An index older than 1.44 has no such table and these rules answer nothing there.

```
drag-lint lint-all --db <project.sqlite> --rule is-always-true
drag-lint lint-all --db <project.sqlite> --rule argument-narrows
```

| Rule | Default | Reports |
|---|---|---|
| `is-always-true` | OFF since 2.9 | `x is T` where the static type of `x` already descends from `T`: the test only asks whether `x` is nil |
| `is-never-true` | OFF | `x is T` that no object can answer yes to: two classes where neither descends from the other, or a sealed class against an interface it does not implement, either way round. Proof only: both ancestries followed to the end and no homonym; a class that is not sealed against an interface stays silent, a descendant may implement it. The sealed half needs a 1.46 parse (`symbols.directives`) |
| `upcast-then-downcast` | ON | `TLeaf(TBase(x))` or `(x as TBase) as TLeaf` where `x` already is a `TBase` |
| `with-on-temporary` | ON | `with TFoo.Create do` with no free in the body and no owner taking the object |
| `interface-holder-of-non-refcounted` | OFF since 2.9 | An interface variable assigned a `TComponent` / `TNoRefCountObject` / `TSingletonImplementation` descendant (a variable, `as`, a constructor, `Self`) |
| `argument-narrows` | ON | A variable, field or function result passed to a narrower by-value numeric parameter of a project routine |
| `redundant-cast` | ON | Also `T(a.b)`, `T(F(x))` and `x as T`; the index overrules the per-file type map for `T(x)` |
| `unsafe-typecast-without-is` | OFF | Also `T(a.b)` and `T(F(x))`; with a row in `ref_types` the rule fires only when both ends are classes and the cast narrows; since 1.67 `X is not T` / `not (X is T)` guards, an object the routine built with `T.Create*` and `Result := inherited NewInstance` count as guards; since 2.9 a cast on an argument that the call takes as `out` is silent, because the call overwrites the variable and never reads it; since 2.18 `X.ClassType = T` and `X.InheritsFrom(T)` count as guards, so does a guard with `{$IFDEF}` inside the type name, and `T(F)` in an anonymous method is silent when F is its parameter and the call that takes the method also takes the class T; when an ancestor of the static type is in no index only a cast to a known descendant is reported (the target may be an ancestor); since 2.18 a guard protects what it guards and not the whole routine: the branch that runs when the test says yes, the code behind a guard whose other branch leaves (`if not (X is T) then Exit;`), the code under a Boolean that the test has set, and no longer a cast before the test, in its other branch, or behind an assignment to `X`; behind `X.ClassType = Y.ClassType` what is known of the class of `X` is known of `Y`; `lint <file>` without an index judges by the class declarations of the file and by the common RTL and VCL classes of the units it uses, and is silent when it does not know a type; since 2.20 also silent: the copy from `TFieldClass(F.ClassType).Create`, the result of a call that got the class as an argument (`FindComponentOf(TButton)`), and `TComboBox(Sender)` in an event handler that only the form file names, each time for an event of a `TComboBox` (for a DevExpress editor also an event of its `Properties`) |

| `ui-access-in-thread-typed` | ON (1.47) | Thread code reads, writes or calls a member of a receiver whose static type is a UI class, directly or over resolved calls; see below |
| `quit-from-thread` | OFF (1.47) | Thread code calls `PostQuitMessage`, `Application.Terminate`, `Halt` or `ExitProcess`: it ends the process, or posts WM_QUIT to the worker's own queue, from the wrong thread; see below |

## `ui-access-in-thread-typed`

The typed answer to "does a thread touch the VCL". `ui-access-in-thread` (lexical, no index) and
`ui-access-in-thread-transitive` (`ui_affinity`) keep their ids, so their `dl:ok` markers stay valid.

| Question | Answer |
|---|---|
| Thread code | `Execute` of any `TThread` descendant through the indexed ancestry; a lambda or named routine passed to `TThread.CreateAnonymousThread`, `TTask.Run`, `TTask.Create`, `TTask.Future` or `TParallel.For` |
| UI classes | Descendants of `TControl`, `TCustomForm`, `TFmxObject`; `TApplication` and `TScreen`. `Application` and `Screen` count as globals when unbound and the unit names a Forms unit but not `SvcMgr` or `WebBroker` |
| What fires | `Label1.Caption := x`, `if Label1.Visible`, `Label1.Hide`, `TLabel(x).Hide`, `TLabel.Create(nil)`, `Memo1.Lines.Add` (because of `Memo1`), and a bare `Caption` or `Close` in a form's own lambda or method when the library declares it on a UI class |
| Over calls | Up to 5 certain call edges; the finding sits on the call in the thread code and prints the path and the first access |
| Safe | The arguments of `Synchronize`, `Queue`, `ForceQueue`; a body naming `MainThreadID` or `CurrentThread`; a called routine naming `Synchronize` or `Queue` (taken to marshal itself) |
| Silent | An untyped receiver, a subscript, a `with` body, a stored lambda; a member the project declares (a plain field of a form; its methods are followed as calls); `Tag`, `Name`, `ClassName` and the other `TObject` / `TComponent` data; `Application.Terminated`, `ExeName`, `Handle` |
| Never constructed | An `Execute` whose class nothing in the project names outside its own method headers (no `TExit.Create`, no variable, no descendant, no `class of`) still fires, as a `hint` with ` (class never constructed)` appended: the code is wrong but does not run today (1.47) |
| Not UI here | `TStrings`, `TBitmap`, `TCanvas`, menus: `Lst.Add`, `Bmp.Canvas` stay silent. A `TStrings` held apart from its control has no type that names the control |

It needs the library index for the ancestry: without it only `Application` and `Screen` answer.
A project class named `TControl`, `TTask` or the like silences that name in the files that can see it: its own unit and the units that use it. Before 2.8 it silenced the name for the whole index.

## `quit-from-thread`

Same thread code as `ui-access-in-thread-typed` (`Execute` of a `TThread` descendant, a lambda or routine passed to
`TThread.CreateAnonymousThread`, `TTask.Run` / `Create` / `Future`, `TParallel.For`), so the two share one walk. Ships OFF; opt in with `--enable quit-from-thread`.

| Question | Answer |
|---|---|
| What fires | `PostQuitMessage(0)`, `Winapi.Windows.PostQuitMessage`, `Application.Terminate`, `Halt`, `Halt(n)`, `ExitProcess(n)` written in the thread body itself |
| Safe | The arguments of `Synchronize`, `Queue`, `ForceQueue` (they run on the main thread); a nested routine or a lambda nobody starts on a thread |
| Not followed | A quit reached over a called routine (`ui-access-in-thread-typed` follows call edges; this rule does not, yet) |
| Silent | `Self.Terminate` / `Terminate` of the thread itself; the same calls outside thread code; a project that declares its own `TThread` |
| Never constructed | As above: a hint with ` (class never constructed)` appended |

Real finding it was written for: a thread's `Execute` in a real client application calls `PostQuitMessage(0)` from a worker.
It needs the library index for the ancestry.
## What keeps a rule silent

An expression has a static type only as a single name, a member chain, a call, a hard cast or an `as`.
A subscript has none: the row of `List` in `List[i]` types the list, not the element. Neither has a
bare name inside a `with` body, because it may bind to a member of the with-expression.

A class's ancestry is `type_ancestors` in the project, continued by name in the library index. A
homonym keeps only the ancestors every class of that name shares, so it can silence a rule but never
make one fire. Without a library index a class on a library base has an incomplete ancestry.

`argument-narrows` skips overloaded callees (the resolver's overload choice is not proof of a
width), `var` and `out` parameters, constants and expressions other than a single name, chain or call.
Library callees are not checked.

`with-on-temporary` reports constructors only: a function's result may be owned elsewhere. Since 2.12 the first argument counts as the owner
when it can be the object that frees the new one: `Self`, or an object of a class that is no stream and no string list.

## `is-never-true`: what can fire in code that compiles

`is-never-true` is a rule (OFF by default) since 1.51; `sealed` is stored in `symbols.directives` since the 1.46
parse. Measured with dcc64 37.0 (2026-12-04):

| shape | compiler | rule |
|---|---|---|
| `Obj is TOther`, the two classes unrelated | E2010 | fires -- so in compiling code a finding of this shape means a wrong ancestry in the index |
| `Obj is IFoo` (an object against an interface) | E2015 for every class | fires on a sealed class -- the same: only on code that does not compile |
| `Intf is TSealed`, TSealed does not implement the interface | compiles | fires: the test can never succeed (the real finding) |
| `Intf is TOpen` (not sealed) | compiles | silent: a descendant may implement it |

Measured: 0 findings on two large application index copies (neither declares a `sealed` class), 0 on the 85
library units that type-test against one of the library's 302 sealed classes. It stays OFF.