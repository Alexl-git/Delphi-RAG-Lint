# Constructor order, native callbacks, dataset loops and three shapes of one unit

Since 2.9. Six rules without an autofix. `local-used-only-in-nested-routine` is **ON** by default; the other five are **OFF**. Switch one on with `--enable <id>` or in the
configuration, or run it alone:

```text
drag-lint lint-all --db App.sqlite --rule override-reads-field-set-later
```

A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Severity | Reports | Runs in |
|---|---|---|---|
| `override-reads-field-set-later` | warning | a base constructor calls an override, and the override reads a field that its own constructor sets later | `lint-all` |
| `exception-escapes-native-callback` | warning | an exception leaves a `stdcall` or `cdecl` routine that Windows or another library calls | `lint-all` |
| `dataset-loop-without-disablecontrols` | hint | a loop over a dataset that a grid or edit control of the same form shows | `lint-all` |
| `function-body-omits-result-type` | hint | `function TFoo.Bar;` above the body, without parameters and result type | `lint`, `lint-all` |
| `local-string-set-empty-at-start` | hint | `S := '';` before the routine does anything else | `lint`, `lint-all` |
| `local-used-only-in-nested-routine` | hint | a local variable that one nested routine alone uses | `lint`, `lint-all` |

## override-reads-field-set-later

`virtual-method-in-constructor` reports every virtual call in a constructor. Most of them do no harm. This rule reports the pair
that goes wrong, at the read: the constructor of the descendant calls `inherited Create` first, the base constructor calls the
virtual method, and the override reads a field that still has the value of a new object.

It follows the calls of the base constructor on its own object, up to three calls deep. Every step must run each time: a call, a
read or a write inside an `if`, a `case` or a loop is not used. Silent when the override tests the field (`Assigned`, `<> nil`, a
comparison, a Boolean), leaves early before the read, or sets the field itself; when the constructor sets the field before
`inherited`; and when it sets `nil`, `0`, `False` or `''`.

## exception-escapes-native-callback

The routine must be `stdcall` or `cdecl`, and its address must go to foreign code: as an argument of a routine without a body in the
project, into a field of a record such as `WndClass.lpfnWndProc`, or into a local variable. An exported routine counts too. The message names the
shortest way to the `raise`, up to four calls deep. Only a `raise` of the project counts; what the VCL or the RTL may raise does not.

A `try..except` around the raise, or around a call on the way, makes the rule silent, whatever its handlers say. So does an
address that goes into a variable outside the routine, or to a routine of the project.

## dataset-loop-without-disablecontrols

`while not Q.Eof do` or `repeat .. until Q.Eof` with `Q.Next` inside. `Q` is a component of the form, a data source of the same
form file names it, and a grid or data-aware control of the same form file names the data source. A dataset of a data module is
silent, because nothing shows which of its data sources is on the screen.

Silent when the routine, a routine it calls, or a routine that calls it uses `DisableControls` or `BeginUpdate`; when the routine
takes the dataset off its data source; and in `OnCreate` and constructors.

## function-body-omits-result-type

Delphi accepts the short form when the declaration stands in the interface section or in the class. One finding for each body.

## local-string-set-empty-at-start

Delphi sets every local `string`, `AnsiString`, `UnicodeString`, `UTF8String` and `RawByteString` to an empty text. Only the first run of
assignments of constants counts: behind any other statement the variable may have a value. `Result` is not a local variable: it can
hold an old value, so `Result := ''` is needed and is never reported.

## local-used-only-in-nested-routine

Reported only when a statement of the nested routine sets the variable before the routine reads it. If it reads first, the
variable carries a value from one call to the next and must stay where it is. Silent also for a nested routine that calls
itself, for a `with` in the outer routine, and for a compiler directive in it.

## Measured

Eleven code bases: four applications, six open source libraries and drag-lint. "Read" is the number of findings compared with the source.

| Rule | Findings | Read | Right |
|---|---|---|---|
| `local-string-set-empty-at-start` | 252, of them 151 in one application with generated code | 47 | all |
| `dataset-loop-without-disablecontrols` | 57 | 20 | all; about a quarter runs before the form is visible or over a few records |
| `local-used-only-in-nested-routine` | 28 | 28 | all |
| `function-body-omits-result-type` | 12 | 12 | all |
| `exception-escapes-native-callback` | 3 | 3 | all; too few to say more |
| `override-reads-field-set-later` | 1 | 1 | right; too few to say more |

The last two are rare, and each finding was a defect: a multimedia timer callback that raises an exception, and a stream that reads its
first block with the wrong size.
