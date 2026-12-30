# Seven rules about names, parameters, calls and directives of one unit

Since 2.9. They have no autofix. All seven are **OFF** by default (`var-param-could-be-out`, which needs an index, was on until 2.12). Switch one on with `--enable <id>` or in the
configuration, or run it alone:

```text
drag-lint lint-all --db App.sqlite --rule mixed-and-or-without-brackets
```

A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Severity | Reports | Runs in |
|---|---|---|---|
| `mixed-and-or-without-brackets` | hint | `A or B and C`: `and` binds tighter, the text means `A or (B and C)` | `lint`, `lint-all` |
| `same-call-twice-in-a-row` | warning | a call that loads, assigns, clears, opens, closes, saves or frees, twice in a row with the same arguments | `lint`, `lint-all` |
| `inline-body-after-call` | hint | an `inline` routine that is called above its body: the call is not expanded | `lint`, `lint-all` |
| `warning-message-off-not-restored` | hint | `{$WARN X OFF}` for one routine that stays off for the rest of the unit | `lint`, `lint-all` |
| `var-param-could-be-out` | hint | a `var` parameter that every path writes before it is read | both, with an index |
| `local-hides-unit-level-name` | hint | a local variable or parameter with the name of a variable, a constant or a function without parameters that is visible there | both, with an index |
| `interface-name-used-only-here` | hint | a routine or constant of the interface section that only its own unit uses | `lint-all` |

## mixed-and-or-without-brackets

One finding for each condition, on the first `and` that is an operand of an `or`. Silent when nothing shows that the
operands are Boolean, because `and` and `or` also work on bits: `Style and not WS_POPUP or WS_THICKFRAME`.

This is what it finds in real code. The second `or` was meant for the letter only, and the index is read behind the end:

```pascal
if (K <= Words.Count) and (Words[K] = 'A') or (Words[K] = 'B') then
```

## same-call-twice-in-a-row

Reported only for names that start with a word for a state: `Load`, `Assign`, `Clear`, `Free`, `Open`, `Close`, `Init`,
`Copy`, `Save`, `Sort`, `Reset`, `Update`, `Refresh`, `Register`, `Validate`. `Add`, `Delete`, `Next` and `Read` mean
something else the second time; `BeginUpdate` and `EnableControls` count; `SetTab` of a report adds one more tab. Silent when an
argument is a call, and when a remark stands beside the call or between the two.

## inline-body-after-call

The compiler expands an inline routine only where it has already read the body. Tested with Delphi 13: with the body below the
call it makes a normal call, and gives no hint and no warning. One finding for each routine, on its first call. Silent for
overloads, for virtual methods and for calls from other units: they read the whole unit first.

## warning-message-off-not-restored

[[rules]] has `warnings-off-not-restored` for `{$WARNINGS OFF}` and `{$HINTS OFF}`, and `directive-not-restored` for the other
switches. This one is about one message by its name. Silent when the directive stands above the first routine (it is meant for the
whole unit), when no routine follows, when the unit uses `{$POPOPT}`, and when the message is set to `ON`, `DEFAULT` or `ERROR`
later.

## var-param-could-be-out

`out` tells the caller that no value goes in. Silent when a path leaves the parameter as it is, when a part of a record is written, and
when somebody else dictates the signature: an interface, an event, a virtual method, a form file. Silent also for texts, interfaces, dynamic
arrays and records that hold one: with `out` the caller clears the variable before the call, so `Clean(S, S)` would lose its text.
`drag-lint code-list var-params` lists those too, with a remark.

## local-hides-unit-level-name

Reports a name of the unit when it stands above the routine, and a name of the interface section of a unit in the `uses` clause.
A name of another unit of the project is silent: the compiler does not see it. A function with parameters is silent.
A field or a property of the class is the matter of `local-shadows-field`.

## interface-name-used-only-here

Runs only for a program. A package or a library has users that the index does not know, so the rule says nothing there.
When a second program compiles the unit, its index is asked. A unit that another program of the repository lists, and whose index
the run does not have, is silent. **A program that finds the unit through its search path only is not seen**: a test program often does
that. Give every program that uses the units an index, and name them in `drag-lint.json`, before you believe this rule.

`drag-lint code-list own-unit` has the list of all such names, types and variables included, without the question about other programs.

Silent also: a name in an include file or in code that is switched off, a name that the interface section, an inline routine or a generic
type needs, overloads, `Register`, exported routines, and a list of constants when one of the list is used elsewhere.

## Measured

32 code bases, applications and open source libraries. The rules that need an index ran on eight of them, `interface-name-used-only-here`
on two applications. "Read" is the number of findings compared with the source.

| Rule | Findings | Read | Right |
|---|---|---|---|
| `mixed-and-or-without-brackets` | 260 | 75 | all; a bit mask found at first is silent now |
| `inline-body-after-call` | 91 | 25 | all |
| `var-param-could-be-out` | 419 | 26 | all |
| `local-hides-unit-level-name` | 84 | 34 | all; often a harmless short name such as `cr` |
| `interface-name-used-only-here` | 102 | 102 by a text search | 87; the others are used by test programs whose index the run did not have |
| `same-call-twice-in-a-row` | 4 | 4 | all; too few to say more |
| `warning-message-off-not-restored` | 4 | 4 | all; too few to say more |

A rule for `goto` into a loop was tried and left out: one finding in 32 code bases, and that one was meant so.

A rule for your own words in comments and texts is a query you write yourself: see "Your own words in comments and texts" in
[[own-rules]].
