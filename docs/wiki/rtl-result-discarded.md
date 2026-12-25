# rtl-result-discarded, and five rules that find more since 2.8

## rtl-result-discarded

**OFF** by default (`drag-lint lint <file> --db <db> --rule rtl-result-discarded` or `--enable`), category
`bug-patterns`, severity `warning`, no autofix.

```pascal
Trim(Name);                           // Name still has its spaces
Name.Replace('a', 'b');               // so does this one
IncDay(Start, 7);                     // Start is the same day
IntToStr(Count);                      // does nothing
```

The compiler accepts a function called as a statement, so nothing tells you that the new value is lost. The
rule knows the functions of `System.SysUtils`, `System.StrUtils` and `System.DateUtils` that only
return a value, and the methods of a string that return a new string. For a function that takes the
value to change, the message shows the assignment that was probably meant.

There is no automatic fix on purpose: `discarded-effect-free-result` removes such a statement, and here
the statement is usually right and the assignment is missing.

Silent:

* A function that can be called for its side effect or its exception (`StrToInt`, `ForceDirectories`).
* `S.Insert(..)`: it changes the string itself.
* A routine or method of your own project with the same name, and a call inside `with`.
* A class of your own with a method `Trim` or `Replace`, and `TStringBuilder.Replace`.

Measured on 8 code bases: 2 findings, both real errors in library code (a `TrimRight` and an
`IncMilliSecond` whose result is lost). That is too few to switch the rule on for everybody.

## What the other rules find since 2.8

| Rule | Default | New |
|---|---|---|
| `unneeded-forward-declaration` | ON | `forward` at a routine: always in the interface section, elsewhere when nothing between it and the body names the routine. A name in an `asm` block or in a directive such as `{$NODEFINE Name}` counts; one in a comment does not. An overloaded routine is left alone |
| `local-shadows-field` | ON | a local variable with the name of a property of its class. A parameter with that name stays silent: that is normal in a setter |
| `unconditional-recursion` | ON | a call in both branches of an `if`, in a condition, in the body of a `try`, and after an `if`, `case` or loop that cannot leave the routine. A call that reaches an overload, a nested routine or a routine of another unit with the same name is no longer reported |
| `boolean-comparison-precedence` | ON | `A = B and C` when both sides of the `and` are proven Boolean. A bit test (`Flags and MASK = 0`) is not a Boolean operand and stays silent |
| `constant-index-out-of-range` | ON | a constant index into a local dynamic array after `SetLength` with a constant length |

See also: [[object-model-rules]], [[v154-expr-rules]], [[nil-use-and-hiding-rules]].