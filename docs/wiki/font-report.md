# font-report

Lists the fonts a Delphi project sets, and every place that sets one.

An application that grew for years often has many fonts, some of them by accident: a control pasted
from another form, a name typed in a different spelling. `font-report` shows which fonts there are,
which units use them and which ones are cheap to remove. The same list tells you which fonts must be
present at the customer.

It needs no index. It reads the files and changes nothing.

## Running it

```
drag-lint font-report (--project <x.dproj|x.dpr|x.dpk> | --root <folder>) [--places]
                      [--json | --html] [--output <file>] [--allowed-fonts <file>]
```

| Flag | Meaning |
|---|---|
| `--project <file>` | the project's own units, the units they use, and the `.dfm` beside each unit. A `.dpr` needs no `.dproj`, so Delphi 5 projects work. Library units are left out |
| `--root <folder>` | every Delphi file below a folder, also a form without a unit |
| `--places` | text output: one line per place |
| `--json` | everything as JSON, schema `font-report/1` |
| `--html` | everything as one page |
| `--output <file>` | write to a file instead of the screen |
| `--allowed-fonts <file>` | also write the fonts that do not come with every Windows, once, as the setting `allowed_fonts`; a file that is there is not changed |

For a page you can click through:

```
drag-lint font-report --project App.dpr --html --output fonts.html
```

Select a font to see its units, and a unit to see its places. A place is a link: it opens the source in
RAD Studio (or in VS Code, if you choose that at the top), and its text is the path and the line, so the
page is also useful where no link works. RAD Studio opens a `.dfm` in the form designer and selects the component of that line.
Close the form again before you replace a font in it: the dialog refuses while the designer holds the form, and names the forms to close.
The page is one file, fetches nothing, and follows the light or dark setting of your system.

### In RAD Studio

Choose `drag-lint > Reports > Fonts of the project`. The page of the active project opens in the drag-lint Chart window; no index is needed.
It is read from the files on disk, so save first when you want your last changes in it.

Select a font and press **Replace this font...** to go on with [font-replace](font-replace). The button is there in RAD Studio and in the DL
Console; in a browser it is not shown.

### In the DL Console
The [DL Console](dl-console) shows the page in its window, for a Delphi 5 project too: open the project, go to the **Charts** tab,
pick **Project: Fonts** and press **Show**. No index is needed. Select a font, then a unit; a click on a place opens the file.

To land on the line, name your editor when you start the console:

```
dl-console.exe --project C:\Work\App.dpr --open-with "code -g {file}:{line}"
```

Without `--open-with` the file opens in the program Windows has for it, at the top. The line of a binary form is the line of its
text form, so an editor that opens the binary file cannot show it.

## What is a place

A place is where a font is **set**. A control with `ParentFont = True`, or an inherited control that takes
the font of its ancestor form, sets nothing and is not counted.

* **Forms** (`.dfm`, text and binary): `Font`, `TitleFont`, `Style.Font` and every other property whose name
  ends in `Font.Name` or `FontName`, on any component and in collection items such as grid columns. The
  line of a binary form is the line of its text form.
* **Code**: `Label1.Font.Name := 'Arial'`, also inside `with`, with joined strings, and with a string
  constant of the same file or of a unit the file uses.

Three kinds of place have no known font. They are listed apart, never left out:

| Kind | Example |
|---|---|
| computed | `Label1.Font.Name := GetFontName(1)`; also a value `Font.Handle` gets |
| copied | `Label1.Font.Assign(Edit1.Font)`, `Label1.Font := Edit1.Font` |
| no name | an inherited control that changes only the style; the name comes from the ancestor form |

## The marks

* **not installed on this machine** -- Windows would show another font. This is about the computer that made
  the report, not about your customers' computers. If Windows has a fixed replacement (`MS Shell Dlg`), it
  is named.
* **same as ... but for case or spaces** -- `Arial` and `ARIAL` are one font for Windows, but two spellings in
  your sources.
* **one place only** -- the cheapest font to remove.

Each font also says where it **comes from**: Windows 10 and 11, new in Windows 11, an optional feature of Windows, Office, another Microsoft
product, or in no Microsoft list. The rules in [font-rules](font-rules) report the fonts your users may not have.

To replace a font in the whole project, use [font-replace](font-replace).

The sizes are points at the `PixelsPerInch` of the form, 96 when the form does not say. `-` or "not set here"
means the place gives only the name. A size such as `13 px` is a positive `Font.Height`, which includes the
gap between lines.

## How large the letters are

Since 2.12. For each font and size in points the report gives the height of the small letters in pixels on a screen of 100, 125, 150 and 200 %. On the page, under **Sizes**, stand also the height of the
capitals, the width of a stroke and the height of a line, and each font and size is drawn as Windows draws it, with Tahoma 8 below it. A font with lower letters than Tahoma 8 gets the size
that reaches it and the Form Check command that shows what then no longer fits. The JSON (`letters`) adds the inner leading, the width of a sample text and the height up to which the font asks for no smoothing.

A font that is not on this PC is not drawn: Windows would draw another one. Its numbers come from a table when it is a usual font. The limit and its sources: [Fonts too small to read](font-sizes).

## Fonts your colleagues need

The fonts that do not come with every Windows, with the units that use them and whether they are installed here. A developer without one of them sees and saves the forms with another font.
`--allowed-fonts drag-lint-lint.json` makes the list a setting; see [font-rules](font-rules). The report names fonts and copies none: how a font may be passed on is in its licence.

## What it does not read

* `CreateFont`, `CreateFontIndirect` and `LOGFONT` calls; the result put into `Font.Handle` is listed as computed.
* FireMonkey forms (`.fmx`), and report files that are not part of a `.dfm`.
* Conditional directives are not evaluated: both branches are read.
* The licence of a font. The report says where a font comes from, not what you may do with it.

## Fonts in the SBOM

`drag-lint sbom --fonts` lists the same fonts in the software bill of materials as external components: needed,
not delivered. See [sbom](sbom.md).

## Exit codes

0: written. 1: the output cannot be written. 2: wrong or missing arguments; or the report is written and a file was not read, or not to its end:
it is named in the report and on stderr. 3: unknown flag.
