# bare-reraise-outside-handler and equals-overload-not-override (NEWRULE26-1, 2.6)

Two lint rules for code that compiles cleanly and fails, or does nothing, at run time. Both are
**OFF** by default (`drag-lint lint <file> --rule <id>` or `--enable <id>`), category `bug-patterns`,
severity `warning`, no autofix.

| Rule | Severity | Default | CWE | Autofix |
|---|---|---|---|---|
| `bare-reraise-outside-handler` | warning | **OFF** | CWE-703 | no |
| `equals-overload-not-override` | warning | **OFF** | CWE-697 | no |

## bare-reraise-outside-handler

```pascal
procedure P;
begin
  raise;                 // no exception is being handled here
end;
```

A bare `raise;` re-raises the exception the enclosing `except` section is handling. Outside every
handler there is none, so the call fails at run time with an invalid-pointer error and the original
problem is lost. The rule reports a `raise` with no exception object that is not inside the handler
part of a `try .. except` of its own routine.

Reported: a `raise;` in the routine body, in a `finally` section, in the `try` body of a
`try .. except` (before `except`), and in a nested routine or an anonymous method written inside a
handler (a new scope: the handler around it is not active when it runs).

Silent: `raise;` after `except` (the statement list of a bare handler, the body of `on E: X do`,
the `else` part), at any depth of `if` / `for` / `begin..end` below it, and in a `finally` that is
itself written inside a handler. `raise Exception.Create(..)` and `raise E;` are not bare.

A routine that only re-raises and is meant to be called from a handler
(`procedure ReRaise; begin raise; end;`) is reported too: the rule cannot see its callers. Mark it
with a `dl:ok` review that names the callers.

## equals-overload-not-override

```pascal
TFoo = class
  function Equals(const AOther: TFoo): Boolean;     // overload: TList.Contains never calls it
end;
```

`TObject.Equals(TObject)` is the virtual method the RTL calls (`TList<T>.Contains`, `IndexOf`,
`TDictionary`, `TObject.Equals` itself). An `Equals(const AOther: TFoo)` next to it is a new
overload: every RTL caller still gets reference equality. The rule reports a class method named
`Equals` with one parameter whose type is a class (proven by the index) other than `TObject`, in a
class that declares no `override` of `Equals`.

Silent: the class also overrides `Equals(TObject)` (the typed overload is then a convenience); the class
lists `IEquatable<T>` (the typed method is the interface method and the generic comparers call it);
the parameter is an interface, a record or a type the index cannot prove to be a class (a class that
implements an interface method called `Equals` is implementing, not overloading); `Equals` with two
parameters (a static comparer); records and helpers; a run without an index. Sibling of
`equals-without-gethashcode`.

## Measured

Sampled on 2026-12-23 with the 2.6 engine on private indexes of 16 source trees (drag-lint itself, two application trees, spring4d, JCL, JVCL,
Indy, OmniThreadLibrary, GExperts, Virtual-TreeView, graphics32, Abbrevia, AsyncPro, DelphiAST, Delphi_Mocks, DUnitX); `bare-except`,
run on six of them as a positive control, found 1 to 138 sites each.

* `bare-reraise-outside-handler`: **0 findings** on all of them. A bare raise outside a handler is a run-time failure, so shipped
  code seldom has one. The fixture (6 reported shapes, 7 silent controls) is the evidence that the rule fires; a 20-site judgement
  was not possible because there are no sites.
* `equals-overload-not-override`: the first version reported 26 sites (JCL 23, OmniThreadLibrary 2, GExperts 1). 21 of them (20 in
  JCL, the OmniThreadLibrary `IGpBuffer` site) were interface methods called `Equals` that a class implements: false positives, so
  the rule now stays silent when the parameter is not a class. Four typed class overloads were left (`TJclRegion.Equals`, two of
  them, `TWideStrings.Equals`, `StringBuilder.Equals`), all marked `reintroduce`: deliberate API methods that callers invoke
  directly, so not the bug either. The rule now stays silent on `reintroduce`. After both changes: 0 findings on the 16 trees.
  Judged: 0 true positives, 25 false positives (21 interface, 4 reintroduce); the GExperts site was not read and went silent with
  the interface rule. The rule has no confirmed real hit, which is why it ships OFF.