# Bug-shape rules: comparisons and calculations that cannot mean what they say

Eight lint rules for short expressions that compile cleanly and give the wrong answer. Each one reads the syntax tree;
where a type matters, the rule reports only when the type is proven and stays silent otherwise.

```
drag-lint lint <unit.pas> --rule operand-applied-twice
drag-lint lint-all --db <project.sqlite> --rule pchar-address-compare,equals-unrelated-types
```

| Rule | Severity | Default | CWE | Fix |
|---|---|---|---|---|
| `pchar-address-compare` | warning | ON | CWE-597 | no |
| `operand-applied-twice` | warning | ON | CWE-682 | no |
| `min-max-constant-result` | warning | ON | CWE-682 | no |
| `char-range-almost-complete` | warning | ON | - | no |
| `epsilon-compare-without-abs` | warning | **OFF** | CWE-697 | no |
| `equals-constant-result` | warning | **OFF** | CWE-697 | no |
| `equals-without-nil-check` | warning | ON | CWE-476 | no |
| `equals-unrelated-types` | warning | ON | CWE-1024 | no |

None of them has an automatic fix: the right correction depends on what the code was meant to do.

## pchar-address-compare

`PChar(A) = PChar(B)` (also `<>`, `PWideChar`, `PAnsiChar`) compares two addresses. Two strings with the same text in
two variables are "different". Compare the strings, or call `StrComp`.

Silent: `PChar(A) = 'text'` and `PChar(A) = B` (the compiler converts the pointer and compares the text), a cast of a
`Pointer` or `PChar`, an operand of unknown type, and two plain `PChar` variables -- comparing positions in one buffer is
normal.

## operand-applied-twice

`Total:= Total + X + Total` and `Inc(Total, Total + X)` add the running total a second time.

Silent: `N:= N + N + X` (the copies stand side by side: a doubling), `Inc(I, I + 1)` (every other term is a constant: the
step to a child index), copies that cancel (`Dec(T, T + X - Y)`), strings, and a variable whose type is not a known number type.

## min-max-constant-result

`Min(Max(V, 5), 3)` is 3 for every V: the bounds, or the two functions, are swapped. Bounds may be literals or numeric
constants of the unit, in any argument order.

## char-range-almost-complete

`['a'..'y']`, `['A'..'Y']`, `['0'..'8']` in a set or a case label: the last character of the class is missing.

Silent when the missing character is written on its own in the same routine (`'A'..'Y': Succ(C); 'Z': carry`).

## epsilon-compare-without-abs

`(A - B) < 0.001` is also True when A is far below B. An equality test with a tolerance needs `Abs(A - B)`. The tolerance
is a constant above 0 and at most 0.01, or a name such as `Eps` or `SingleEpsilon`.

Silent: `(A - B) > Eps` (a one-sided check), a condition that also orders the two values, `repeat .. until`, differences
with a known sign (`Hi - Lo`, `X - Trunc(X)`), and elapsed time.

OFF by default: a one-sided limit ("not more than Eps above B"), such as a point-in-circle test, is written the same way.
Turn it on to review numeric code.

## The Equals family

* `equals-constant-result` -- an `Equals` override whose whole body is `Result:= True` (or False). OFF by
  default: the few cases found were deliberate test helpers.
* `equals-without-nil-check` -- an `Equals(Obj: TObject)` override that reads a member of `Obj` (through a cast, `as`, a
  local copy or `Obj.ClassType`) without any `is`, nil, `Assigned` or `Supports` test. `Equals(nil)` is then an access
  violation.
* `equals-unrelated-types` -- `A.Equals(B)` where neither class descends from the other, and `A.ClassType = TFoo` where
  TFoo does not descend from A's class. Needs `--db`; silent when an ancestry is incomplete or A's class has an `Equals`
  of its own for another type.

## Left to the compiler

Delphi already reports these, so there is no rule: an `Equals` with another parameter type and no `override` (W1010, also
with `overload`; `reintroduce` is the deliberate form), `=` between two unrelated classes, interfaces or class references
(E2010), and a `for` loop whose constant bounds make it empty (H2135, also through named constants).
