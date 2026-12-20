# Overflow tests, floating-point counters, NaN and random ranges

Eight rules on arithmetic that looks right and is not, and a wider `fillchar-args-swapped`. All are ON by default and none
has an automatic fix, because each correction changes what the program computes.

| Rule | CWE | Severity | What it reports |
|---|---|---|---|
| `overflow-test-after-arithmetic` | CWE-190 | warning | `if A + B < A then` -- the test runs after the sum it is meant to guard |
| `float-loop-counter` | CWE-1077 | warning | a while / repeat loop that counts in steps of 0.1 |
| `math-argument-out-of-domain` | CWE-682 | warning | `Ln(0)`, `Sqrt(-1)`, `ArcSin(2)` |
| `nan-comparison` | CWE-1077 | warning | `if X = NaN then` |
| `abs-of-smallest-integer` | CWE-190 | warning | `Abs(Low(Integer))`, `Abs(S.GetHashCode) mod Size` |
| `xor-used-as-power` | CWE-480 | warning | `2 xor 8` |
| `random-constant-range` | CWE-682 | warning | `Random(1)`, `RandomRange(5, 6)` |
| `randomize-in-loop` | CWE-335 | hint | `Randomize` inside a loop |

They run on a single file (`drag-lint lint MyUnit.pas`). With a project index, `overflow-test-after-arithmetic` and
`float-loop-counter` also know the types of fields and unit variables. A routine, constant or enum value of your own with
the name of an RTL routine is recognised and not reported.

## overflow-test-after-arithmetic

Reported on integers, in three situations, and the message says which one:

* The sum is computed in more bits than the operands have (`Word + Word`, `Cardinal + Integer`): it cannot wrap, so the test
  is never true for operands that are not negative.
* `{$Q+}` is in force: the sum raises `EIntOverflow` before the comparison runs.
* The unit has no `{$Q}` directive: the project options decide, and the test works in one build and raises in another.

```pascal
if A + B < A then Overflow;        // reported
if A > High(A) - B then Overflow;  // silent: tested before the sum
{$Q-}
if A + B < A then Overflow;        // silent for Integer: the sum wraps as intended
```

## float-loop-counter

The variable must start at a constant.

```pascal
while X < 1.0 do X := X + 0.1;     // reported: 11 passes, not 10
while X < 1.0 do X := X + 0.25;    // silent: the step is exact in binary
while X < 0.95 do X := X + 0.1;    // silent: the limit lies between two steps
while X < Limit do X := X + Step;  // silent: the step is not known
while A > Pi do A := A - 2 * Pi;   // silent: brings an angle into range, does not count
```

## math-argument-out-of-domain

`Sqrt`, `Ln`, `Log10`, `Log2`, `LnXP1`, `LogN`, `ArcSin`, `ArcCos`, `ArcCosh`, `ArcTanh` and `Power`. The argument is a constant
expression, or a local that holds the same constant on every path to the call. A value the routine tests first is silent.

## nan-comparison

NaN is not equal to anything, not even to itself: `=`, `<`, `>`, `<=`, `>=` and `SameValue` always answer False, `<>` always
True. Use `IsNan(X)`.

## abs-of-smallest-integer

`Low(Integer)` has no positive counterpart, so `Abs` returns it unchanged, also when the result is stored in an Int64. A hash
value can be any Integer, this one included:

```pascal
Bucket := Abs(Key.GetHashCode) mod Size;         // reported: can be negative
Bucket := (Key.GetHashCode and MaxInt) mod Size; // silent
Bucket := Abs(Key.GetHashCode mod Size);         // silent
```

`-Low(Integer)` written as a constant is a compiler error already.

## xor-used-as-power, random-constant-range, randomize-in-loop

`2 xor 8` is 10, not 256; only decimal literals are reported, `$2 xor $8` reads as a bit mask. `Random(N)` returns 0 to N - 1, so
`Random(1)` is always 0. `Randomize` belongs at program start, once.

## fillchar-args-swapped

Now also reports a value other than 0 in the count position (`FillChar(Buf, $FF, SizeOf(Buf))`,
`FillChar(Buf, Ord(' '), SizeOf(Buf))`) and a count held in a variable (`FillChar(P^, 0, Len)`). Swapped arguments of
`StringOfChar` need no rule: the compiler rejects them.
