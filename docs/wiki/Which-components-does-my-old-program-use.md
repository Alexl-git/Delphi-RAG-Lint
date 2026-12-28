# Which components does my old program use?

You have an old program, perhaps in Delphi 5, with a hundred forms or more. You want to move it to a new Delphi or replace a component
library, and first you want to know: which components are on the forms, how many, and which of their properties are really used?
This page shows the way with nothing but the sources: a `.dpr`, no `.dproj`, and no index of the Delphi library.

drag-lint runs on 64-bit Windows and does not need Delphi. If the old Delphi lives in a virtual machine, copy the source folder out of it.
Nothing here changes your files.

## 1. The forms, without any preparation

```
drag-lint component-report --project C:\Work\OrderDesk.dpr --library-db none
```

Text and binary form files are read directly. For a small sample the answer is:

```
read: 2 form(s), 0 of them binary; 0 code file(s)
5 component(s) of 3 class(es)

TSpeedButton  3 in 2 form(s)   unit not known
    set in forms: Caption 3, Left 3, Flat 1
    events:       OnClick 1
TPackGrid  1 in 1 form(s)   unit not known
    set in forms: Top 1, Width 1
```

`Flat 1` means: one of the three buttons has another value than the default. Form files without a program (a folder of common forms, for
example) are read with `--root <folder>` instead of `--project`.

## 2. The code too

A property can also be set in code, and a component can be created there. For that drag-lint needs an index of your program, made once:

```
cd C:\Work
drag-lint index --project OrderDesk.dpr --db _D-RAG\OrderDesk.sqlite --library-db none --target-compiler 5
drag-lint component-report --project OrderDesk.dpr --library-db none
```

```
TSpeedButton  3 in 2 form(s), created 1 time(s) in code   unit not known
    set in forms: Caption 3, Left 3, Flat 1
    events:       OnClick 1
    code set/read: Flat 1/0, Enabled 1/0
```

`--target-compiler 5` stands for Delphi 5; write `7` for Delphi 7. See [target-compiler](target-compiler).

## 3. Which unit, which library

Without an index of the library, drag-lint does not guess the unit of a class. It says `unit not known`. If your Delphi came with source
code, or the component library did, build an index of these folders and name it:

```
drag-lint index "C:\Program Files\Borland\Delphi5\Source" --db lib-D5.sqlite --target-compiler 5
drag-lint component-report --project OrderDesk.dpr --library-db lib-D5.sqlite --by-library
```

Do not take the library index of a new Delphi for this: it names units and classes that Delphi 5 does not have.

## 4. As a page

```
drag-lint component-report --project OrderDesk.dpr --library-db none --html --output components.html
```

writes one page. Select a class to see its properties and every component with its line; a click opens the form file there. The
[DL Console](dl-console) shows the same page: open the `.dpr`, go to the **Charts** tab, choose **Project: Components**, press **Show**.

## 5. Will the new component do?

```
drag-lint component-report --project OrderDesk.dpr --library-db new-library.sqlite --class TPackGrid --fit cxGrid.TcxGrid
```

compares each property and event you use with the new class. Here the index is the one of the **new** library, because that is where the new
class is. If the old class is in no index, names are compared, but types and event parameters are not, and the report says so. How to go on:
[component-report](component-report) and [convert-scaffold](convert-scaffold).

## What is not known, and when

Every report ends with a list `not known`. Nothing is left out silently.

| | forms only | with the index of the program | with an index of the library too |
|---|---|---|---|
| components, forms, properties, events in form files | yes | yes | yes |
| properties set and read in code | no | yes | yes |
| components created in code | no | yes, a guess when the class is in no index | yes |
| unit and library of a class | no | only for classes of your own program | yes |
| units that give no component and no type (`--units`) | no | no | yes |
| does another class fit (`--fit`) | the new class must be in an index | the same | also types and event parameters |

A property that keeps its default is not in a form file, so it is not in the report either. A component whose properties are read only
through a common ancestor in code (`(Sender as TControl).Tag`) counts for the ancestor.
