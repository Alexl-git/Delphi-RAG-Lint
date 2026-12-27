# Results nobody uses, arguments that never differ, and datasets saved open

Since 2.9. Three rules without an autofix. `dataset-active-in-form` is on by default, the other two are **OFF**. Switch one on with `--enable <id>` or in the
configuration, or run it alone:

```text
drag-lint lint-all --db App.sqlite --rule function-result-never-used
```

A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Severity | Reports | Runs in |
|---|---|---|---|
| `function-result-never-used` | hint | no call in the program uses the result of a function | `lint-all` |
| `parameter-always-same-value` | hint | every call gives a parameter the same literal, or no call ever gives an optional parameter | `lint-all` |
| `dataset-active-in-form` | warning | a dataset is saved with `Active = True`, or a database connection with `Connected = True`, in a form file | `lint`, `lint-all` |

## When all calls are known

The first two rules compare all calls of a routine. They stand once at its declaration and name up to three callers. They are silent as soon as one use may be missing:

* the routine is virtual, a message handler, published, exported, or the accessor of a property, or it carries out a method of an interface;
* it is generic, or a method of a generic type;
* it is taken as a value: an event handler, a callback;
* a string that is looked up at run time holds its name (`MethodAddress`, `GetProcAddress`);
* its name stands in an `{$IFDEF}` branch that the index did not compile;
* a call with its name could not be bound;
* another program that has an index uses it, or another program without an index lists its unit;
* the project is a package, or has no program, and the routine can be seen from outside;
* it has the name of a routine of the RTL or of Windows and stands in for it;
* only automated tests call it.

## function-result-never-used

A failure goes unseen at every place, or the function is really a procedure. Also silent for a function

* with a `var` or `out` parameter: the answer comes back there;
* that returns its own class, or the type of its first parameter: it is made to be chained;
* that gives back what it added or made (`AddItem`, `CreateNode`), unless the result is a Boolean.

`function-result-ignored` reports single calls whose result is dropped; this rule reports the function, once.

## parameter-always-same-value

Three calls or more, and only literals count: a constant has a name that says why the value is what it is, and it can change. A call of the routine from itself that hands on
its own parameter does not count. Also silent for

* a parameter that another routine beside it has too: `ReadString` and `ReadInteger` with a `Section` each;
* a number in a group of parameters, such as `X, Y: Integer`: a point, a size, a range;
* the owner of a component, and a parameter whose name says that it is a filler (ADummy, Reserved);
* routines of an automated test;
* a parameter taken over from a routine of Windows or of the RTL (2.10): `RegOpenKeyExView` calls `RegOpenKeyEx` and hands on its `ulOptions`, always 0. The library routine must have a parameter of that name, and its name must be part of the name of the wrapper. This needs the library index.

## dataset-active-in-form

The class decides, not the name of the property: many components have an `Active` that opens nothing, for example a printer link or a page. The class is
followed to `TDataSet` or `TCustomConnection` in the project and in the library index; when that way is not known, the name of the class decides. Silent for

* a dataset that keeps its rows in memory, unless it fetches them from a provider;
* a component whose `ActiveStoredUsage` or `ConnectedStoredUsage` leaves out `auRunTime`: FireDAC then ignores the setting in the running program.

The default policy of `disallowed-dfm-property` reports the same places by the name of the class. While `dataset-active-in-form` is on, that rule leaves them to it, so each place is reported once.

## Measured

127 indexes: applications, open source and component libraries with their demos, and drag-lint. The same line in two indexes
counts once. "Right" means: true, and worth a change.

| Rule | Different findings | Read | Right |
|---|---|---|---|
| `function-result-never-used` | 293 | 44 | 37 |
| `parameter-always-same-value` | 109 | 49 | 41 |
| `dataset-active-in-form` | 68 | 39 | 39; 7 of them in applications, the others in demos |

What was not right: public routines of a library, which programs outside the index use (a normal run leaves library units out); routines that copy the
shape of a Windows call. Among the right ones: view models whose "send the changes" returned False, and no caller looked.