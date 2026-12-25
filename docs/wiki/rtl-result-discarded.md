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

Date functions of a library count too, for example `JvJCLUtils.IncDay(Alarm, 1);`. The rule needs an index for them: every
routine of that name in it must be a function that returns a `TDateTime` and takes its arguments by value. A routine that
changes a `var` parameter is silent.

There is no automatic fix on purpose: `discarded-effect-free-result` removes such a statement, and here
the statement is usually right and the assignment is missing.

Silent:

* A function that can be called for its side effect or its exception (`StrToInt`, `ForceDirectories`).
* `S.Insert(..)`: it changes the string itself.
* A routine or method of your own project with the same name, and a call inside `with`.
* A class of your own with a method `Trim` or `Replace`, and `TStringBuilder.Replace`.

Measured on 8 code bases: 14 findings, all real errors in library code: a `TrimRight`, an `IncMilliSecond`, and two copies of
an alarm clock whose repeated alarm never moves on (6 calls each). These are 3 causes, too few to switch the rule on for everybody.

## What the other rules find since 2.8

| Rule | Default | New |
|---|---|---|
| `unneeded-forward-declaration` | ON | `forward` at a routine: always in the interface section, elsewhere when nothing between it and the body names the routine. A name in an `asm` block or in a directive such as `{$NODEFINE Name}` counts; one in a comment does not. An overloaded routine is left alone |
| `local-shadows-field` | ON | a local variable with the name of a property of its class. A parameter with that name stays silent: that is normal in a setter. In a class method only class variables and class properties count: it cannot reach the others |
| `public-field` | ON | a field of a class without ancestor and without a visibility word, which is public. With an ancestor it may be published and stays silent; a class of fields only stays silent as before |
| `unconditional-recursion` | ON | a call in both branches of an `if`, in a condition, in the body of a `try`, and after an `if`, `case` or loop that cannot leave the routine. A call that reaches an overload, a nested routine or a routine of another unit with the same name is no longer reported |
| `boolean-comparison-precedence` | ON | `A = B and C` when both sides of the `and` are proven Boolean. A bit test (`Flags and MASK = 0`) is not a Boolean operand and stays silent |
| `constant-index-out-of-range` | ON | a constant index into a local dynamic array after `SetLength` with a constant length |

See also: [[object-model-rules]], [[v154-expr-rules]], [[nil-use-and-hiding-rules]].