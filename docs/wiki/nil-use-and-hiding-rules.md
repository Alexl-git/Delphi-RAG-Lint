# nil-then-used, property-reads-other-field, bare-free-in-finally and member-hides-ancestor-member

Four lint rules for code that compiles cleanly and does something else than it says. All four are
**OFF** by default (`drag-lint lint <file> --db <db> --rule <id>` or `--enable <id>`), category
`bug-patterns`, severity `warning`, no autofix.

| Rule | Severity | Default | CWE | Autofix |
|---|---|---|---|---|
| `nil-then-used` | warning | **OFF** | CWE-476 | no |
| `property-reads-other-field` | warning | **OFF** | none | no |
| `bare-free-in-finally` | warning | **OFF** | CWE-404 | no |
| `member-hides-ancestor-member` | warning | **OFF** | none | no |

## nil-then-used

```pascal
L:= nil;
L.Run;                                // fails at run time

if FIcon = nil then
  FIcon.Assign(Application.Icon);     // the test is the wrong way round
```

The rule follows a routine statement by statement and reports a member, a call, an index or a `^` on a
variable that is nil on **every** path that reaches the use: after `X:= nil` or `FreeAndNil(X)`, in
the `then` branch of `X = nil` and `not Assigned(X)`, in the `else` branch of `X <> nil` and
`Assigned(X)`. `and`, `or` and `not` are followed. One use is reported per nil value.

Silent:

* `X.Free`, `X.DisposeOf`, constructors and class methods, members of a class helper, and methods that test
  `Self` for nil. `X.Create` on an instance belongs to `constructor-call-on-instance`.
* A variable that one path sets to an object, that is passed to a routine (it may be a `var`
  parameter), or that another routine can reach once any call has run.
* `P^` as a whole argument: a `var` parameter gets the address and reads nothing.
* Properties of the class (the getter decides) and references through a dot (`A.B.C`).
* Routines with `goto`, `asm`, `absolute` or a compiler directive in the body.

## property-reads-other-field

```pascal
property Width : Integer read FWidth  write FHeight;    // reported
property Height: Integer read FHeight write FHeight;
```

A value written to `Width` is never read back, and `Height` changes. The rule reports a property that
reads one field and writes another field of the same class, when one of the two is read by another
property or carries the name of one.

Silent: an accessor that is a method (reading through a getter and writing the field is normal), and
a second field that no other property uses (a pending or default value).

## bare-free-in-finally

```pascal
L:= TStringList.Create;
try
  L.Add('a');
finally
  Free;                               // frees Self; L is left
end;
```

In a method, `Free`, `Self.Free` or `Destroy` without a receiver destroys the object whose method is
running. The rule reports it in a `finally` section when a local object was created before the `try` and that
section does not free it.

Silent: every such local object is freed somewhere in the routine, returned, or created with an owner; the call
stands inside `with L do`; a routine that is no method.

## member-hides-ancestor-member

```pascal
TBase  = class  public Count: Integer; end;
TChild = class(TBase)  public Count: Integer; end;    // two fields: which one is used depends on the reference
```

Class members are compared too since 2.9: class variables, constants, class methods and class properties.

```pascal
TStock = class  public class var Total: Integer; const Limit = 5; procedure Check; end;
TShop  = class(TStock)  public class var Total: Integer; const Limit = 7; end;

procedure TStock.Check;
begin
  if Total > Limit then ..             // a TShop too compares TStock.Total with 5
end;
```

A constant that repeats the inherited one (`Limit = TStock.Limit`) stays silent.

Right: one class variable in the ancestor, and a virtual class function for a limit that differs:

```pascal
TStock = class  public class var Total: Integer; class function Limit: Integer; virtual; procedure Check; end;
TShop  = class(TStock)  public class function Limit: Integer; override; end;
```

The rule reports a field, a variable, a constant, a method or a property that has the name of a visible member of an
ancestor, or of the class a `class helper` extends. It needs an index; ancestors in the platform library are followed.

Silent:

* `reintroduce`, `override`, `overload`, `message` and `abstract` methods, constructors and destructors. A
  method that hides a **virtual** method belongs to `hides-ancestor-virtual`; in a class helper, which that rule does not read,
  it is reported here since 2.8.
* `private` members of another unit and `strict private` members: the descendant cannot see them.
* `property Color;` without a type (it only raises the visibility), and a property that only names
  inherited or overridden accessors.
* A function or property of another type, a method with other parameter types, an array property over a
  plain one: a typed view of the inherited member.
* A method that implements an interface of the class, a published event handler
  (`FormCreate(Sender: TObject)`) of an inherited form, a `UnitName` beside `TObject.UnitName`, and an interposer
  class (`TEdit = class(TEdit)`).

## Measured

Measured on 2026-12-24 with `lint-all` on private indexes of 25 source trees: applications, component
libraries, and the VCL, RTL, FMX, data and Indy sources of Delphi. A rule is ON by default only when at
least 16 of 20 findings read by hand are true and worth a change.

| Rule | Findings | Read by hand | True | Default |
|---|---|---|---|---|
| `nil-then-used` | 6 different places | all 6 | 6 | OFF: fewer than 18 exist |
| `property-reads-other-field` | 1 | 1 | 1 | OFF: fewer than 18 exist |
| `bare-free-in-finally` | 0 | 0 | -- | OFF: no finding to judge |
| `member-hides-ancestor-member` | 514 without JVCL, about 1,000 in JVCL | 20 | 6 | OFF |

* `nil-then-used`: a tray icon and a delete routine with the nil test the wrong way round, a DirectX
  helper and a copy loop that use a variable they have just set to nil, and two deliberate crashes in test
  code. Earlier versions also reported a branch that cannot run and `P^` passed to a `var` parameter; both
  are silent now.
* `property-reads-other-field`: `property Version read fVersion write fDataVersion` in a resource tool
  of JVCL, beside `property DataVersion read fDataVersion write fDataVersion`.
* `bare-free-in-finally`: the fixture is the only evidence that it fires.
* `member-hides-ancestor-member`: all 20 do hide a member, and 6 are worth a change (a second field
  or event of the same name). The other 14 are wrappers that replace an inherited API on purpose. Run it
  as a review list, not as a gate.
* Class variables, constants and class properties (2.9): 19 more findings in 23 code bases, all constants, all read. Nine give a
  control another default than its ancestor has (code of the ancestor keeps the old one), ten are the version number of an
  API class. 20 of the methods were read too: all hide a method, most of them on purpose.
