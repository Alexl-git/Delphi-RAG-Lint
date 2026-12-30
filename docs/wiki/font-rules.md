# font-rules -- fonts a PC does not have, and font files that go out with the program

Five lint rules, all **OFF by default**: which of them matters depends on the PCs of your users. They read text and binary `.dfm`
files and the code. No re-parse is needed.

| Rule | Severity | Reports |
|---|---|---|
| `font-needs-windows-11` | warning | a font that is new in Windows 11: Segoe UI Variable, Segoe Fluent Icons, Cascadia Code and Mono, the Semibold styles of Sitka |
| `font-needs-office` | warning | a font Microsoft lists for Office only, such as Garamond, Century Gothic, or a cloud font such as Aptos |
| `font-is-optional-in-windows` | info | a font of an optional Windows feature, such as Meiryo (Japanese) or Arial Nova (Pan-European) |
| `font-not-from-windows` | info | a font in none of these lists: another maker's, your own, or a typing error (`SegoeUI`) |
| `font-file-shipped` | warning / info | a font **file** that is linked into the program, loaded by it or installed by its setup |

```
drag-lint lint-all --project App.dproj --db <db> --enable font-needs-windows-11,font-needs-office
drag-lint lint MainForm.pas --rule font-not-from-windows
```

## Naming a font and shipping one are two things

Four rules are about **names**. Naming a font distributes nothing and needs no licence. The problem is the layout: where the font is
missing, Windows shows another one without an error, and texts are wider, narrower or cut off.

`font-file-shipped` is about **files**. Microsoft's font FAQ says "you may not redistribute the Windows fonts". For a font of Office
the licence of Office counts. For any other font its own licence decides, and the rule only reminds you to read it.

None of this is legal advice. drag-lint reads names in files; it does not know what licence you have.

## Your PCs: three settings

In `drag-lint-lint.json` (see [lint-config](lint-config)), at the top level:

```json
{
  "lowest_windows": 11,
  "office_installed": true,
  "allowed_fonts": ["Acme Sans", "Acme*", "LiberationSans-Regular.ttf"]
}
```

| Setting | Effect |
|---|---|
| `lowest_windows` | 10 (default) or 11, the oldest Windows your program runs on. 11 silences `font-needs-windows-11` |
| `office_installed` | `true`: every PC has Office. Silences `font-needs-office`, and optional fonts Office has too |
| `allowed_fonts` | fonts and font files you use on purpose, for example because your setup installs them. A `*` at the end is any rest |

`allowed_fonts` is also the list a team agrees on: every developer has the same fonts, and a font outside the list is reported on each PC and on the build server, whether it is
installed there or not. For *only these fonts*, also without the fonts of Windows, there is [font-not-allowed](old-forms). `drag-lint font-report --allowed-fonts drag-lint-lint.json` writes it once. An example with two developers: [fonts too small to read, and fonts that are not on this PC](font-sizes).

A company with Windows 11 and Office everywhere sets the first two and hears only about optional fonts Office does not have and about
fonts in no list.

## Where a finding appears

* **Form**: once per font, at its first place, with the number of the other places. A form cannot hold a `dl:ok` comment; use
  `allowed_fonts`.
* **Code**: at each place. A constant is followed, with an index also into another unit.
* **Silent**: Windows 10 fonts, `MS Shell Dlg` and the old bitmap fonts, a font of Office in an Excel or Word document, a font name that is not
  in English (the lists have the English names only), and every font the program looks for first:

```pascal
if Screen.Fonts.IndexOf('Cascadia Code') >= 0 then
  Memo1.Font.Name := 'Cascadia Code'
else
  Memo1.Font.Name := 'Consolas';
```

A routine of your own counts as such a check when its name holds `Font` and `Exist`, `Install` or `Avail`, as in `FontExists('Aptos')`.
With an index a check in any unit of the project counts. A form whose unit checks its own `Font.Name` is silent as well.

## Repair

There is no automatic fix: which font replaces another is a decision about the look. [font-replace](font-replace) changes a font in all
forms and code and shows every place first. [font-report](font-report) lists all fonts and says where each comes from.

## Font files

| Where | What is read |
|---|---|
| `{$R x.res}` | the resource file, or the `.rc` beside it, reported on its line |
| `AddFontResource`, `AddFontResourceEx`, `AddFontMemResourceEx` | the file name in the call; a call without one is an info |
| Inno Setup `.iss`, NSIS `.nsi` `.nsh`, WiX `.wxs` `.wxi` | with `lint-all --project`: scripts in the project folder, and those elsewhere in the repository that name your program file. `Source: "fonts\*"` is looked up on the disk |
| `.dproj` | `RcItem`, `RcCompile`, `DeployFile` |

The name stored inside the font file decides, when the file can be read; otherwise its file name. A file with an open licence, such as
the SIL Open Font License, is an info: do what the licence asks for.

Not read: archives, setup programs of other makers, fonts the build copies with a script, and web fonts.

## The list

693 names, from Microsoft's pages of 25 December 2026: `docs\research\windows-fonts-2026-12` holds the table with the source of each row.
Not known are the fonts of Windows Server and of Office versions without Microsoft 365. Windows can also have fonts from other
programs; the rules cannot see that.
