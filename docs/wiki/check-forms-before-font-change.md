# Check all forms before you change the font

Since 2.11. An old program uses MS Sans Serif 8, and you want Segoe UI 9. Each text gets wider and higher, and some no longer fit. This page shows the commands in order: look first,
change then, repair, take back. All of them were run in this order on a small project with a `.dpr` only.

You do not need a new Delphi for it, and Delphi does not have to run. A project without a `.dproj`, as in Delphi 5, is named by its `.dpr`. Save everything in Delphi first and
have a copy of the sources: the commands read and write the files on the disk.

## 1. Look at the forms as they are

```text
drag-lint index --project C:\Work\Shop.dpr
drag-lint form-check --project C:\Work\Shop.dpr --html C:\Temp\before.html
```

The first command builds the index, the second one draws every form and puts a numbered frame around each finding. Open the page in a browser. Both write nothing into your sources.
What is wrong already has nothing to do with the new font. Repair it first, or keep the page to compare.

## 2. Ask what the new font would do

```text
drag-lint form-check --project C:\Work\Shop.dpr --font-change "MS Sans Serif:8=Segoe UI:9" --html C:\Temp\after.html
```

Still nothing is written. A finding marked `new` comes from the font. `kept` was there before, `unsure` could not be judged before.

```text
1. new: line 14 [dfm-label-overlap] NameLabel (TLabel, AutoSize): 13 x 9 px of the text 'Name of the customer' lie under NameEdit (TEdit, AutoSize).
2. new: line 21 [dfm-text-cut] Fixed (TLabel, fixed size): the text 'Name of the customer' is 119 px wide and has room for 104 px: 15 px of it are cut.
```

Try other fonts and sizes until you like the number of new findings.

## 3. Change the font

```text
drag-lint font-replace --project C:\Work\Shop.dpr --from "MS Sans Serif" --to "Segoe UI" --size-map "8=9"
drag-lint font-replace --project C:\Work\Shop.dpr --from "MS Sans Serif" --to "Segoe UI" --size-map "8=9" --apply
drag-lint index --project C:\Work\Shop.dpr
```

The first line is the preview, the second one writes. Each changed file gets a backup beside it, `<file>.before-write-dfm-<time>`. To take this step back, copy the backup over
the file. The third line brings the index up to date. More: [font-replace](font-replace).

## 4. Give the texts room

```text
drag-lint form-realign --project C:\Work\Shop.dpr --html --output C:\Temp\realign.html
drag-lint form-realign --project C:\Work\Shop.dpr --apply
drag-lint index --project C:\Work\Shop.dpr
drag-lint form-check --project C:\Work\Shop.dpr --html C:\Temp\repaired.html
```

The first line shows each form before and after. The second one writes all forms or none. The last one shows what is left for you. Not everything can be repaired; each refusal
has its reason. More: [form-realign](form-realign).

**Forms with AutoScroll.** A form with `AutoScroll = True`, the default in Delphi 5, stores its outer size, with the frame of the window. The room inside is then not known, and
form-realign refuses it: *the form scrolls, so the file stores its size with the window frame*. If the form does not need scroll bars, set `AutoScroll` to `False` in the Object
Inspector and save. Delphi then writes `ClientWidth` and `ClientHeight`, and the form can be repaired.

## 5. Take it back

```text
drag-lint form-realign --project C:\Work\Shop.dpr --undo
```

The forms get the exact content they had before step 4. It refuses when a form was changed since. The font of step 3 stays.

## What the report cannot see

No finding is not a promise. The report reads form files and code; it does not start the program. It cannot see:

* **Texts of the running program**: translations, data, captions set in code. An edit, a memo or a data field is judged in height only.
* **Controls that code creates, moves or resizes.**
* **Fonts that are not installed** on the computer that runs drag-lint. MS Sans Serif is a font with fixed sizes; between those, Windows takes the next one.
* **Classes that were not measured**: own controls that draw in their own way, rich edits, trees, grids of other makers. Of a string grid the form file has no titles.
* **Skins, and columns that fit themselves to the grid.**
* **How an old Delphi loads the form.** When `TextHeight` does not fit the new font, it can scale the whole form. Open each changed form once in your Delphi and look at it.

Two lists in the report of step 1 help with that. *Possible, look yourself* names places that look wrong in the form file, but code can change them, or the font is not there; each has
its reason. *Not judged* names controls the rules could say nothing about. With `--font-change` these lists are left out, so read them in step 1.
