# component-report

Counts the components on the forms of a Delphi project, with the properties and events that are really set.

Before you replace a component library you want to know how much of it you use: 108 speed buttons, or three; the caption and
the click, or forty properties. `component-report` reads the form files and tells you. With `--fit` it also says what the new class
cannot take over.

It reads text and binary `.dfm` files and changes nothing.

## Running it

```
drag-lint component-report (--project <x.dproj|x.dpr|x.dpk> | --db <file.sqlite> | --root <folder>)
                           [--library-db <file.sqlite|none>] [--class <A,B>]
                           [--by-library | --by-unit] [--units] [--places]
                           [--fit <class>] [--json | --html] [--output <file>]
```

| Flag | Meaning |
|---|---|
| `--project <file>` | the forms of the project's own units. A `.dpr` needs no `.dproj`, so Delphi 5 projects work |
| `--db <file>` | the project index; without `--project`, the form files are those the index names. May be repeated |
| `--root <folder>` | every form file below a folder |
| `--library-db <file>` | the index of the libraries; `none` = work without one |
| `--class A,B` | only these classes, with all their properties and [their values](#the-values) |
| `--by-library`, `--by-unit` | group the classes |
| `--units` | units of the uses clauses that give a unit no component and no type |
| `--places` | file, line, component and handler of each count |
| `--fit <class>` | can this class take the place of the classes given with `--class`? |
| `--json` | the same as JSON, schema `component-report/1` |
| `--html` | one page with links to the source, see below |
| `--output <file>` | write to a file instead of the screen |

Do you have an old program and no library index? Read [Which components does my old program use?](Which-components-does-my-old-program-use).

## The page

`--html --output components.html` writes one page with the views **Classes**, **Libraries**, **Units** and **Not known**, and **Fit** in
front when you asked for it. Select a class to see its properties, its events and every component with its line. A click on a component opens
the form file at that line, in RAD Studio or VS Code. The filter takes the name of a class, a unit or a library. With `--places` each property
has its places too; for a large program such a page is big.

- **In RAD Studio:** choose `drag-lint > Reports > Components of the project`. A click opens the form in the designer and selects the component.
- **In the [DL Console](dl-console):** open the project, go to the **Charts** tab, choose **Project: Components** and press **Show**. A `.dpr`
  is enough, so a Delphi 5 project works.

## What is counted

```
TSpeedButton  108 in 12 form(s)   Buttons [Delphi]
    set in forms: GroupIndex 98, Glyph.Data 12, Flat 11
    events:       OnClick 97, OnMouseDown 1
    code set/read: Down 14/9, Enabled 6/0
```

- **108 in 12 form(s)**: components that a form file declares. The form itself is not one of them.
- **set in forms**: the number of components whose form file sets the property. Delphi writes only values that differ from the default,
  so a property that is not in the list has its default everywhere.
- **changed in descendant forms**: a form that inherits from another one can change its components. Those blocks are counted apart, and
  a property they set counts there.
- **code set/read**: places in code. `Button1.Font.Color := clRed` counts as `Font.Color` of the button.
- **created in code**: constructor calls. A class that is on no form and only created in code has a row of its own.

A property of a collection item is shown with the collection: `Columns[].Width`. It counts once per component.

## The values

Since 2.13. With `--class` each property has a line of its own with the values in the form files, the most frequent first:

```
> drag-lint component-report --project App.dpr --class TPanel
TPanel  34 in 9 form(s)   Vcl.ExtCtrls [Delphi]
    set in forms:
      BevelOuter 23: bvNone 20, bvLowered 3; not set: 11 (default bvRaised)
      Color 2: clWhite 2; not set: 32 (default clBtnFace, or as the parent, an action or code sets it)
      Caption 9: 9 different values; not set: 25
```

The eleven panels without a line are easy to overlook: they have a raised edge, because that is the default.

- **not set** counts components whose form file does not have the property. The change of an inherited component in a descendant form counts as a
  value, not here.
- **default** is the `default` clause of the property, read from the source of its class. It needs an index that has the class (the library index for the
  VCL). It is left out where it is not known, for example for a text or for a frame.
- **or as the parent, an action or code sets it**: the property has a `stored` clause, so a missing line does not always mean the default.
  `Color` of a panel with `ParentColor` is an example.
- `(data)`, `(lines)` and `(items)` stand for a picture, a list of texts and a collection. A long text is cut.
- For a property of a collection item, such as `Columns[].Width`, the values count per item.

`--json` has the same for every class: `values` (with `value` and `count`), `not_set`, `default` and `default_may_differ`. The page of `--html`
has a column **Values in the form files**.

## Without an index

The form files are read directly, so the counts of components, properties and events need no index. Code, units and libraries do.
What is missing is listed at the end under `not known`; it is never left out silently. Build the project index with
[index](index), for Delphi 5 with `--target-compiler 5`.

When the source of a component library is in no index, its unit and library are given as `not known`. Whether a class that is only
created in code is a component is then a guess: it is listed when it is created with an owner, and marked `probably a component`.

## Units that give no component and no type

`--units` lists the entries of the uses clauses from which a unit takes neither a component nor another type. Such a unit is not
always superfluous: it can be needed for a routine or a constant (the number of such names is shown), or for what it does when the
program starts. To find unused units, use the lint rule `unused-unit-in-uses`.

## Does another class fit?

```
drag-lint component-report --project App.dpr --class TSpeedButton --fit cxButtons.TcxButton
```

looks up each property and event that the forms and the code use:

| State | Meaning | Counts as not fitting |
|---|---|---|
| fits | the class has it, published, with the same type; also a value that an ancestor of both classes writes itself | |
| NOT THERE | the class does not have it | yes |
| NOT PUBLISHED | it exists, but a form file cannot set it | yes |
| OTHER PARAMETERS | an event whose handler needs other parameters | yes |
| other type, check | the same name with another type | |
| written by the class itself, check | the old class writes it without a published property, as `Left` of a component that is not visible | |

The exit code is 1 when something does not fit, so a script can stop there. The new class must be in an index. When the old class is
in none, types and event parameters are not compared, and the report says so.

To start the conversion, [convert-scaffold](convert-scaffold) with `--only-used` writes rules for exactly these properties.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | written; with `--fit`: everything that is used fits |
| 1 | `--fit` found a property or event that does not fit |
| 2 | wrong flags, an index that cannot be read, or a class that no index has |
| 3 | unknown flag |