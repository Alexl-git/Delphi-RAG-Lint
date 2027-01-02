# form-colours

Turns fixed colours that are the colour of Windows for their role into the name of that colour. With the standard theme nothing looks different. With a high-contrast theme text and background then change together, and a VCL style you add later has fewer fixed colours in its way.

```text
drag-lint form-colours --project App.dproj                       preview as text
drag-lint form-colours --project App.dproj --all                 also what stays, with the reason
drag-lint form-colours --project App.dproj --code                look at statements in the units too
drag-lint form-colours --project App.dproj --code --apply        write
drag-lint form-colours --project App.dproj --undo                take it back
drag-lint form-colours --project App.dproj --preview-json        the changed lines, for programs
```

`--form uOrder.dfm;uClient.dfm` looks at these forms and their units only.

## What it changes

| Fixed colour | Role | Becomes |
|---|---|---|
| `clWhite`, `$FFFFFF`, `16777215` | background of a field, list, panel, label or form | `clWindow` |
| `clBlack`, `$000000`, `0` | text | `clWindowText` |
| `$F0F0F0`, `15790320` | background | `clBtnFace` |

The value has to be equal. `clSilver` and the greys of older versions of Windows look like a button face, but they are another colour today: they are listed and stay.

With `--code` the same holds for `Edit1.Color:= clWhite;` and `Edit1.Font.Color:= clBlack;` in the unit of the form. A form and its code change together or not at all.

## What stays, and why

`--all` and `--json` name every fixed colour that stays:

| Reason | What it means |
|---|---|
| `meaning` | The name of the control, of a container around it or of the routine says that the colour is a message: `ErrorLabel`, `pnlWarning`, `ShowOverdue`. More words: the option `meaning_names` of `dfm-colour-fixed`. |
| `real-colour` | Red, yellow, navy: no colour of Windows. |
| `looks-different` | A grey that no colour of Windows has for this role. |
| `pair` | Only one half could change. Black on a yellow note stays black; a white form with a navy label stays white, because navy cannot be read on a dark window. |
| `background-not-known` | A picture, or a control nobody knows, lies behind the text. |
| `code-sets-colour` | Code sets the colour: to a value that is not known, in a `with` statement, from another unit, or through `TEdit(Sender)`. Without `--code`: code sets it at all. |
| `code-reads-colour` | Code reads the colour, as in `if Edit1.Color = clWhite` or `ColorDialog1.Color:= Panel1.Color`. `clWindow` is another value. |
| `no-text` | No text lies on it: the field that shows a chosen colour, the paper of a preview, a frame around a picture. |
| `devexpress` | A skin of DevExpress does not follow the colours of Windows. Remove the value and let the skin decide. |
| `vcl-style` | The program has a VCL style. A colour of Windows does not follow it either. |
| `draws-itself` | An event paints the control. |
| `columns` | The columns of a grid have colours of their own. |
| `picture`, `class-not-known`, `transparent-colour`, `index-old` | A line or a picture, or a container with a picture on it; a class of which nothing is known; a form with `TransparentColor`; a unit that is newer than the index. |
| `form-file` | The form was read only in part, or it is UTF-16, which Delphi cannot load. |

## Without a library index

An old Delphi often has no library index. Since 2.11 the command then knows the controls that come with Delphi by their names (`TEdit`, `TPanel`, `TDBGrid`, `TTimer` ...), so forms made of them are repaired as with a library. A class of another library stays unknown: its own colours stay, and so does the background of a form it lies on. The last lines name these classes (`not known, and their own colours and a form they lie on stay: TMyThing`), the JSON has them in `unknown_classes`. A class of your own that descends from a standard control is known. A colour without a text on it is listed as `no-text`, as always.

A form that inherits is looked at together with its ancestor, and a frame with the forms it lies on: a white panel stays white when one of the heirs puts a navy label on it.

## Writing

`--apply` writes all files or none, with a backup beside each, reads them again and compares every value with the plan. A binary `.dfm` stays binary, a unit keeps its encoding. `--undo` gives the files their old bytes; it refuses when one was changed since. In a copied or moved project folder (2.20) the files of that folder are meant: a line says where the undo file was written, and nothing is written in the first folder. When the run also changed a file outside of the project folder, the undo is refused there as a whole.

A form that was not read, or not to its end, is named with the reason, and the exit code is 2. The other forms are planned and, with `--apply`, written. See [form-check](form-check).

The JSON has the schema `form-colours/1`: `items` with `file`, `line`, `control`, `property`, `old`, `new`, `changes`, `reason` and `sentence`; `not_read` and `partly_read` when a form has a gap; `unknown_classes` has the control classes of which nothing is known.

## Measured on real code

On copies of three sets of code (two component libraries with their demos, and samples of RAD Studio) every changed line was read together with the controls around it: 108 changes, 103 right, 4 not certain, 1 without use. The 4 were a white header around a logo and three labels with a red `Color`; both kinds now stay. `--undo` gave every file its old bytes. In 25 sets of code, with `--code`, 470 of 9165 fixed colours become a colour of Windows (298 of them in one program, not read one by one); the largest group of the others, 3660, are real colours.

See also [Colours for light and dark](visual-colours).
