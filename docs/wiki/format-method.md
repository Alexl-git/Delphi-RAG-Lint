# format-method

Formats one method of a unit. Every other byte of the file stays as it was: the other methods, the encoding, the line ends. It works on old Delphi 5 code and needs no installed YADF.

```text
drag-lint format-method --in Orders.pas --line 120                 preview: the method before and after
drag-lint format-method --in Orders.pas --line 120 --apply         write it
drag-lint format-method --in Orders.pas --qname TOrder.Post        the method by name
drag-lint undo-change --in Orders.pas                              take it back
```

The file on disk is read, not the text in an editor: save it first.

## In a window: DL Console

1. Start `dl-console.exe`, open the **Current file** tab and choose the unit.
2. Click a method in the structure on the left, or type a line into **Line**.
3. Press **Format this method**, or choose **Source > Format this method** (Ctrl+D). The page **Format method** shows the method before and after. Nothing is written yet.
4. **Apply** writes the method. **Undo**, or **Source > Undo the last change**, takes it back.

When the file was changed after the preview, **Apply** writes nothing and says so. When it was changed after the write, **Undo** refuses and names the copy of the old text.

## In RAD Studio with the drag-lint plugin

Put the cursor into a method and choose **drag-lint > Format This Method (Ctrl+Alt+O)**, or the same entry in the menu of the editor. The text in the editor is
formatted, saved or not; the file on disk changes when you save. Ctrl+Z takes it back. When you typed something while the formatter was at work, nothing is
changed and a message says so.

## From the Tools menu of Delphi 5 and every later Delphi

1. **Tools > Configure Tools > Add**.
2. **Title**: `Format this method`.
3. **Program**: the full path of `dl-console.exe`.
4. **Parameters**: `--format-method --file $EDNAME --line $ROW --column $COL`, without quotes.
5. Save the file, put the cursor into a method and choose **Tools > Format this method**.

`--file`, `--line` and `--column` were tried in Delphi 5. When the **Macros** list there has `$SAVE` you can put it in front, `$SAVE --format-method ...`; whether Delphi 5 has it was not tried, so save the file yourself until you have seen it work. After **Apply** or **Undo** the IDE has to load the file again; when it does not ask, close and open the unit without saving it.

## Settings

The first one that is found:

1. `--ini <file>`;
2. the nearest `yadf.ini`, from the folder of the unit upwards;
3. your YADF profile, when YADF is used on this machine;
4. `yadf2\method-defaults.ini` beside `drag-lint.exe`: an indent of two blanks, `begin` on its own line, keywords in small letters, no inline variable, no comment behind an `end`.

`--no-ini` goes straight to the last one. To have settings of your own copy that file as `yadf.ini` into the folder of your project and change it there.

## When a method is not formatted

The answer is `refused` with a reason, exit code 1, and nothing is written:

| Reason | What it means |
|---|---|
| `not-found` | There is no method with a body here. Put the cursor between the header of a method and its last end; a declaration in a class, the space between two methods and the main block of a program cannot be formatted. |
| `ambiguous-qname` | Several methods have this name. Choose one by a line inside it. |
| `ambiguous-ifdef-range` | This method is written several times in different $IFDEF branches. Choose one by a line inside it. |
| `range-spans-routines` | The lines belong to more than one method. Choose lines of one method. |
| `range-crosses-conditional` | The method begins in one $IFDEF branch and ends in another, so there is no single text to format. |
| `parse-error-in-range` | The method has a syntax error, or a form of code the formatter cannot read. Compile the unit; when it compiles, this method has to stay as it is. |
| `range-not-on-token-boundary` | The begin or the end of the method was not found exactly, so nothing was changed. |
| `lexer-tree-disagree` | Two readings of the method do not agree, so nothing was changed. |
| `guard-tokens` | The new text would not have had exactly the same code and comments, or the formatter cannot handle this unit. Nothing was changed. |
| `guard-region` | The change would have reached code outside the method. Nothing was changed. |
| `guard-errors` | The unit would have had more syntax errors than before. Nothing was changed. |
| `guard-idempotence` | Formatting this method twice would give two different texts, so the result is not certain. Nothing was changed. |
| `encoding` | The characters of this unit cannot be read and written back without a loss (a damaged character, or UTF-16). Save the unit as ANSI or UTF-8 first. |

## What is checked before a write

The formatted method has the same words of code and the same comments as before, with one exception: a variable list such as `A, B: Integer` may become two lines when your settings ask for it. Formatting the result again gives the same text. The unit has no more syntax errors than before. The file on disk is still the one that was read.

## Time

The unit is read as a whole, so the size of the unit counts, not the size of the method. Measured on a machine that was fully loaded with other work: 20 to 26 seconds for a unit of 20,000 lines.

## Licence

The formatter is YADF2, a program of its own under the Mozilla Public License 2.0. It lies with its licence texts and its source in the folder `yadf2` beside `drag-lint.exe`. drag-lint starts it and reads its answer; drag-lint itself stays under the MIT licence.

See also: [undo-change](undo-change), [Format with YADF](Format-with-YADF), [DL Console](dl-console).