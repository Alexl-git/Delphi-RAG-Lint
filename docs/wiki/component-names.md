# Components named in a string

Since 2.13. `FindComponent('PageOne')` finds a component by its name. The compiler does not check the name, and Delphi's own search for uses does not
show it. When the component leaves the form, the program still compiles, and FindComponent returns nil when it runs. The same is true for a name in a
list:

```pascal
const
  DetailControls: array[0..2] of string = ('NameLabel', 'NameEdit', 'NameBevel');
...
  for var I := 0 to 2 do
    (FindComponent(DetailControls[I]) as TControl).Visible := AVisible;
```

## Who names this component in a string?

`usages`, `query find-callers` (with and without `--resolved`) and `impact` show the strings beside the uses in code and form files:

```
> drag-lint usages --name NameBevel --db App.sqlite
...
named in a string: 1
  uCustomer.pas:41:71  'NameBevel'  in uCustomer.DetailControls
```

Every string whose whole text is the name of the component counts, whatever the case of the letters. It counts in the whole project: the call can stand in
another unit than the form. The string can also be a caption that happens to read the same, so look at the place. A name put together when the program runs
(`'Row' + IntToStr(I)`) is not found.

* JSON: `usages` has the group `named_in_strings` with `file`, `line`, `col`, `text` and `holder` (the constant or routine). `find-callers` has rows of the
  kind `named-in-string`.
* `find-callers` ends with exit code 0 when only strings name the component. `--calls-only` leaves them out: they are no calls.
* The window Find Usages in the IDE has the group "Named in a string".

## Can this component go?

A name in a string is a use for everything that says a component can go:

| Command or rule | What it does with a component that a string names |
|---|---|
| `safe-delete` | refuses with the places, exit code 2, and writes nothing |
| `find-deadcode` | leaves the component and its field out of the list |
| `dfm-component-unused`, `datamodule-component-unused` | no finding |

## Is every name still on its form? (lint rule)

`findcomponent-name-not-on-form` (warning, category bug-patterns, off by default, lint-all only) reads the other way round. It takes each name that
FindComponent gets and looks for it on the form:

```
> drag-lint lint-all --db App.sqlite --rule findcomponent-name-not-on-form
uCustomer.pas:41:71  No component "NameBevel" on TCustomerForm (uCustomer.dfm): FindComponent returns nil for this value of DetailControls, see uCustomer.pas line 58.
```

The name can be a literal in the call, a constant, or an element of a constant array. The rule is silent when the name can exist after all:

* a form it inherits from, a form that inherits from it, or a frame on it has the component;
* code gives a component that name (`Edit.Name := 'NameEdit'`, also `'Row' + IntToStr(I)` and `Format('Row%d', [I])`);
* the name is computed, or the string stands in another place of the project too;
* it is not certain which form is asked: a call through a TComponent variable, inside `with`, or with a FindComponent of your own;
* the code looks on the form first and then in its owner, and one of the two has it.

It is off because it was read on too few programs: 13 sets of real source gave no finding, and the forms of one program just after a clean-up gave 16
findings, all of them true. Switch it on before you remove components from old forms:

```
drag-lint lint-all --db App.sqlite --enable findcomponent-name-not-on-form
```

No library index is needed.
