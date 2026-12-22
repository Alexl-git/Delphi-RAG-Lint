# Text, message and nil-test rules: calls and tests that do nothing

Eight lint rules for code that compiles cleanly and has no effect, or the wrong one. Each one reads the syntax tree and
reports only what it can prove; when a type, a class or a constant is unknown, it stays silent. An index (`--db`) proves
more, none of the rules requires it.

```
drag-lint lint <unit.pas> --rule exception-empty-message
drag-lint lint-all --db <project.sqlite> --rule duplicate-dictionary-key,replace-without-effect
```

| Rule | Severity | Default | CWE | Fix |
|---|---|---|---|---|
| `exception-empty-message` | warning | ON | - | no |
| `self-nil-test` | warning | ON | CWE-570 | no |
| `replace-without-effect` | warning | **OFF** | - | no |
| `duplicate-dictionary-key` | warning | **OFF** | CWE-694 | no |
| `argument-exception-unknown-parameter` | warning | **OFF** | - | no |
| `nil-check-wrong-variable` | warning | **OFF** | CWE-476 | no |
| `nested-comment-marker` | warning | **OFF** | - | no |
| `nil-test-does-not-leave` | warning | **OFF** | CWE-476 | no |

The rules that are OFF found nothing in the 18 000 source files they were measured on, so there is no measured share of
true hits yet. Turn them on for new code, or with `--rule`.

None of them has an automatic fix: the right correction depends on what the code was meant to do.

## exception-empty-message

`raise EFoo.Create('')` and `raise EFoo.CreateFmt('', [..])`: the dialog, the log and the handler show nothing.

Silent: `EAbort` and its descendants (silent on purpose), a class with a constructor of its own, and a class whose
ancestry is not known. For a class of another unit the rule needs `--db`.

## self-nil-test

`if Self = nil`, `Self <> nil` or `Assigned(Self)` in a virtual, dynamic or overriding method. The call reads the method
table of the instance first, so a nil reference fails before the first line of the method. The test is dead code; test the
reference at the call.

Silent where a nil reference does enter the method: static methods (the `Free` idiom), message handlers, `final` methods,
every method of a `sealed` class, and class helpers. The compiler calls all of these directly.

## replace-without-effect

`StringReplace(S, 'a', 'a', [])`, `S.Replace('', 'x')`, `ReplaceStr`, `ReplaceText`: the pattern is empty, or the new text
is the pattern. The result is the input.

Silent: a case-insensitive replacement by the same text (it normalises the case), flags held in a variable, two fields or
globals, and `Replace` on anything that is not a proven string.

## duplicate-dictionary-key

The same constant key in two `Add` calls on one dictionary: the second raises. With `AddOrSetValue` the first value is lost.
A key is a literal, a constant, an enum value or a class name.

Silent when the dictionary is used in any other way between the two calls. For a field or a global any other statement is
enough, because a called method may have cleared it.

## argument-exception-unknown-parameter

`raise EArgumentNilException.Create('AItem')` in a routine without an `AItem`: a renamed parameter or a copied check. The
rule reads words shaped like a parameter (`AValue`, `pValue`) in the messages of `EArgumentException`,
`EArgumentNilException` and `EArgumentOutOfRangeException`.

Silent for a word that is an identifier anywhere in the routine or in the routine around it.

## nil-check-wrong-variable

```
F:= Query.FindField('NAME');
if Assigned(G) then F.Clear;     // F is the one that can be nil
```

The assignment is a `Find..` or `Lookup..` call or an `as` cast, the next statement tests another variable, and the guarded
code uses the first one only.

Silent when the tested variable is part of the assigned expression, is used in the guarded code, or when the condition
holds more than one test. A test that comes after the use is `nil-check-after-dereference`.

## nested-comment-marker

```
A:= 1;  { first step
B:= 2;  { second step }          // B:= 2 is commented out
```

Comments of one kind do not nest. The first comment was not closed, so it ends at the end of the second one, and the
compiler says nothing. The rule reports a comment that follows code on its line, or ends in the closing marker of the other
kind (`{ .. *)`), and that swallowed a statement.

Silent for a block that was commented out on purpose and for comment styles that repeat the opening marker on every line.

## nil-test-does-not-leave

```
if X = nil then Log('x is nil');   // tested, not handled
X.Run;                             // still runs with nil
```

A reference is tested for nil (`X = nil`, `nil = X`, `not Assigned(X)`), the `if` has no `else`, and its branch does not
handle the nil: it does not leave (`Exit`, `raise`, `Abort`, `Break`, `Continue`, `goto`, a `Raise..` or `Throw..` helper,
`Assert(False)`), does not assign X, does not pass X to a call (a `var` or `out` parameter may set it) and does not call a
routine of the same unit that assigns X (a lazy `if FList = nil then CreateList;`) or always raises (a `Refuse(..)`
helper whose body is `raise E.Create(..)`), and, for a dotted X such as
`Pages.ActivePage`, does not reach another member of its holder (`Pages.SelectNextPage(True)` may set it). A later statement of the same block
then dereferences X. The message names the line of that dereference.

Silent when a statement in between assigns X, passes it to a call or tests it again, when the only member reached is
`Free` or `DisposeOf` (both accept nil), and when the condition holds more than the one test. A use that comes before
the test is `nil-check-after-dereference`.

Measured on about 2 800 units (two application trees, their third-party sources and drag-lint itself): no finding is
left. The four it first reported were all handled after all (a helper that always raises, a `Throw..` helper, a lazy
`Start` of a generic class, a member of the holder) and are silent now.

## Covered by another rule

A control character in the source, also inside a string literal, is `control-char`; an invisible character is
`invisible-char`.
