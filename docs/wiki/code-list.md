# code-list

Ten lists of your own code to read before a clean-up.

Nothing in these lists is a defect by itself, so they are not lint findings. A name that only its own
unit uses may be there on purpose; a routine with one call may be easier to read as it is. You ask for
a list when you want to tidy that part of the code.

The verb reads the index and changes nothing.

## Running it

```
drag-lint code-list <list>|all (--db <file.sqlite> | --project <x.dproj>) [--unit <name>]
                    [--json | --html] [--output <file>]
```

| Flag | Meaning |
|---|---|
| `--db <file>` | the index of the project |
| `--project <file>` | finds the index of this project, and also reads the conditional symbols of the project file |
| `--unit <name>` | one unit only |
| `--json` | schema `code-list/1` |
| `--html` | one page: every list can be opened and filtered, and a place opens the source |
| `--output <file>` | write to a file instead of the screen |

In the [DL Console](dl-console): open the project, go to the **Charts** tab, pick **Project: Code lists** and
press **Show**.

## The lists

| List | What is in it |
|---|---|
| `own-unit` | names of an interface section that only their own implementation section uses: they could move there |
| `var-params` | `var` parameters that could be `out` or `const` |
| `used-outside` | names that other units use, with the number of units and places: what a change of the interface touches |
| `duplicate-names` | interface names that several units declare |
| `called-once` | routines with exactly one call and no other mention |
| `recursive` | routines that call themselves, directly or through other routines |
| `marked` | names marked `deprecated`, `experimental`, `library`, `platform` or `inline`, with the number of uses |
| `conditionals` | conditional symbols: where they are defined, undefined and tested, and which are never tested or never defined |
| `literals` | constants, resource strings and string literals |
| `help-contexts` | the help contexts and help keywords of the forms, and those the code sets |

## var-params

Two different results share this list; the column says which one it is.

* **could be `const`**: the routine never writes the parameter. This is the same test as the lint rule
  `var-param-never-written`.
* **could be `out`**: the routine always writes the parameter before it reads it, so the value of the caller
  never matters.

A parameter is left out when somebody else decides the declaration: virtual, overriding and message methods,
methods of an interface, event handlers, exported routines, and routines whose address is taken.

**Read the note of the row before you write `out`.** For a string, an interface, a dynamic array, a variant, or a
record or array that holds one, the row says `out clears the caller's value before the call`. That is a real change
if the routine is called just to release an interface, or if the caller passes the same variable as another
parameter. If the type is not in the index the row says that `out` may do so. For a row without a note, such as an
integer, `out` only tells the reader what the parameter is for.

## What to know before you act on a list

* The index knows one project. `own-unit` and `called-once` do not see a test project or another application
  that shares the unit. Look there first.
* Units outside the project's own folders, such as a library, are not listed.
* `used-outside`, `called-once` and `recursive` need the resolved calls of the index. Without them the report
  says so, and the three lists are empty.
* `recursive` follows calls that are certain. A call through an event or a virtual method that may go to
  several classes is not followed.
* `help-contexts` does not check the numbers against a help project.

## Exit codes

0: written. 1: the output cannot be written. 2: wrong arguments, no such list or unit, or no index.
3: unknown flag.

## See also

[For users of Pascal Analyzer](for-pascal-analyzer-users), [metrics](metrics), [usages](usages), [lint-all](lint-all).
