# Single-precision Math calls and form-file smells (G32 and DFM-R, 1.56)

Two rules, both OFF by default: name them with `--rule` or enable them in the lint config.

```
drag-lint lint <unit.pas> --rule math-single-overload
drag-lint lint <form.dfm> --rule dfm-god-handler
```

## math-single-overload (G-32, warning, bug-patterns, OFF)

`Power` called with ONLY Single variables as arguments (so the Single overload is chosen and the
arithmetic runs in single precision), when the result is assigned to a Double, Extended or Real variable. Reported at the call.

Silent for `Max` and `Min` (the result is one of the arguments, so widening loses nothing), when any argument is a float literal (the compiler then binds the Double overload), when any argument is a Double or Extended, when the result goes to a Single, when the argument type cannot be
resolved, after an explicit `Double(...)` cast, for an integer literal and for a user routine of the same name.

## dfm-god-handler (G-35, hint, structure, OFF)

One event handler wired to `threshold` or more events (default 5) of at least two different event kinds in one form file.
Reported once, at its first binding. One `OnClick` shared by a row of buttons is a single kind and is NOT reported.
Set the limit in the lint config: `thresholds."dfm-god-handler"`.

## dfm-control-overlap

Since 2.10 on its own page, with two more rules: [Controls that overlap](visual-overlap).
