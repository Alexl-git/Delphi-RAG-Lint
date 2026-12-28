# rtl-result-discarded, start-value-lost-in-trygetvalue, and the rules that find more since 2.8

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

Every other function of a library is judged by proof since 2.9, not by its name. The library index holds for each routine
whether its body writes anything but its own variables. The rule reports a dropped call when that is proven, and when the
source of the body and of the functions it calls (four levels) shows no exception, no assembler, no virtual call, no pointer and no `{$IFDEF}`:

```pascal
uses JvJCLUtils;

DelSpace(Name);                       // wrong: Name keeps its spaces
Name:= DelSpace(Name);                // right
```

Silent when the proof fails for one function of that name in the used units, when the project has a routine of that name, and
when an ancestor of the class has such a member or is in no index. Write `JvJCLUtils.DelSpace(Name)` and only that unit counts.
A function without parameters is not reported.

There is no automatic fix on purpose: `discarded-effect-free-result` removes such a statement, and here
the statement is usually right and the assignment is missing.

Silent:

* A function that can be called for its side effect or its exception (`StrToInt`, `ForceDirectories`).
* `S.Insert(..)`: it changes the string itself.
* A routine or method of your own project with the same name, and a call inside `with`.
* A class of your own with a method `Trim` or `Replace`, and `TStringBuilder.Replace`.

Measured on 8 code bases: 14 findings, all real errors in library code: a `TrimRight`, an `IncMilliSecond`, and two copies of
an alarm clock whose repeated alarm never moves on (6 calls each). These are 3 causes, too few to switch the rule on for everybody.

Measured again for 2.9 on 23 code bases: 6 findings, all read, all errors: two dialogs that never add the default extension, a
`Trim(Result)`, a `TrimRight`, an `IncMilliSecond` and a `Remove`. The proof for other libraries found no further error there;
its evidence is the test fixture.

## start-value-lost-in-trygetvalue

**OFF** by default, category `bug-patterns`, severity `warning`, no autofix.

```pascal
Line:= 1;                             // meant as the answer for a missing key
Lines.TryGetValue(Name, Line);        // a missing key makes Line 0, not 1
```

`TryGetValue` of a `TDictionary`, a `TObjectDictionary` or a Spring4D dictionary writes the default of the value type (0, `''`,
`nil`, `False`, the first value of an enumeration) when the key is missing. A start value is safe only when the result is tested:
`if not Lines.TryGetValue(Name, Line) then Line:= 1;`.

Silent when the start value is the default or a constant whose value is not known, when the result is used, when the variable is read
between the two statements or written again right after the call, and for a `TryGetValue` of a class that is no dictionary. It
follows local variables, parameters and `Result`. A class that descends from a dictionary needs an index.

What the other `Try` functions of the RTL leave in the variable when they fail (measured with Delphi 13, 32 and 64 bit):

| Start value lost | Start value kept |
|---|---|
| `TryStrToInt`, `TryStrToInt64`, `TryStrToUInt` (0, or the digits read so far: `'12x'` gives 12), `TryISO8601ToDate` (0) | `TryStrToFloat`, `TryStrToCurr`, `TryStrToBool`, `TryStrToDate`, `TryStrToTime`, `TryStrToDateTime`, `TryEncodeDate`, `TryEncodeTime` |

An ignored `TryStrToInt` is reported by `ignored-must-use-result`, which is OFF by default since 2.8.

Measured on 8 code bases and 24 more files of other libraries that hold such a statement: 5 findings, all right. Too few to
switch the rule on for everybody.

## What the other rules find since 2.8

| Rule | Default | New |
|---|---|---|
| `unneeded-forward-declaration` | OFF since 2.9 | `forward` at a routine: always in the interface section, elsewhere when nothing between it and the body names the routine. A name in an `asm` block or in a directive such as `{$NODEFINE Name}` counts; one in a comment does not. An overloaded routine is left alone |
| `local-shadows-field` | OFF since 2.9 | a local variable with the name of a property of its class. A parameter with that name stays silent: that is normal in a setter. In a class method only class variables and class properties count: it cannot reach the others |
| `public-field` | OFF since 2.9 | a field of a class without ancestor and without a visibility word, which is public. With an ancestor it may be published and stays silent; a class of fields only stays silent as before |
| `unconditional-recursion` | ON | a call in both branches of an `if`, in a condition, in the body of a `try`, and after an `if`, `case` or loop that cannot leave the routine. A call that reaches an overload, a nested routine or a routine of another unit with the same name is no longer reported. Since 2.12 a call of an overloaded name with a local variable is the overload |
| `boolean-comparison-precedence` | ON | `A = B and C` when both sides of the `and` are proven Boolean. A bit test (`Flags and MASK = 0`) is not a Boolean operand and stays silent |
| `constant-index-out-of-range` | ON | a constant index into a local dynamic array after `SetLength` with a constant length |

See also: [[object-model-rules]], [[v154-expr-rules]], [[nil-use-and-hiding-rules]].