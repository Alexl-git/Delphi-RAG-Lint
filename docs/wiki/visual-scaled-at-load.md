# Forms that Delphi multiplies when it loads them

Since 2.15. The rule `dfm-scaled-at-load` (category `visual`, **OFF**, no autofix of `lint-all`; [form-realign](form-realign) repairs it) finds forms that look right in the form designer and wrong in the running program.

```text
drag-lint lint-all --db App.sqlite --target-compiler 5 --rule dfm-scaled-at-load
drag-lint form-check --project App.dproj --target-compiler 5 --html forms.html
```

A wrong and a right example: `drag-lint explain dfm-scaled-at-load`.

## What happens

A form file stores `TextHeight`: the height of a line in the font of the form when the form was saved. Delphi 5 measures the font again when it loads the form. When the two heights differ and `Scaled` is not `False`, it multiplies every control
by *real height / stored height*. That happens when

- a tool, or a person with a text editor, changed the font and not `TextHeight`;
- the font is not installed on the PC of the user and Windows takes another one;
- the PC has another version of the font.

The window grows with its controls only when the file stores `ClientWidth` and `ClientHeight`. With `Width` and `Height`, which Delphi 5 writes when `AutoScroll` is `True`, the window keeps its size, and controls at the right and at the bottom leave it.

## What a finding says

```text
TextHeight = 24, but a line of Segoe UI 16 pt, bold is 30 px high here, so Delphi 5 multiplies the controls of this form by 30/24 when it loads it.
The window keeps its stored Width and Height: OkButton (TButton) ends at 480 of 400 px in width. ...
```

| Severity | When |
|---|---|
| error | the controls become larger, the window does not, and a control that was inside its parent ends outside it |
| warning | the controls become larger, the window does not, and all of them stay inside |
| warning | the controls become smaller: their font does not, so texts can be cut |

No finding: `Scaled = False`, a `TextHeight` that fits, a form that grows with its controls (`ClientWidth` and `ClientHeight`), a font that is not installed here.

## Which Delphi

| Delphi | What it does with `TextHeight` |
|---|---|
| up to 5 | multiplies the form. Read in the source text of its VCL and reported by a user of Delphi 5 with a form; not run on a Delphi 5 here |
| 13 | reads it and does not use it. Measured with a program that loads the form |
| 6 to 12 | not measured; the rule is silent and [Form Check](form-check) says so |

The rule takes the Delphi from the index of the project, or from `--target-compiler`. In a project of Delphi 13 it never fires.

## A font that is not on this PC

The height is measured with the fonts of this PC. For a font that is missing here the rule is silent. Name an installed font that stands in for it: `--font-as "Missing=Installed"` in Form Check, the parameter `font_as` of the rule in the configuration
of `lint-all`, or the environment variable `DRAGLINT_FONT_AS`. So both cases can be looked at: the PC that has the font, and the PC where Windows replaces it.

## How to repair it

1. `Scaled = False`: the form stays as it was drawn. [form-realign](form-realign) writes it, and then looks for cut texts. Delphi then does not adapt the form to another screen scaling either.
2. The right `TextHeight`: the number is in the finding. It helps only where the font is the same.
3. `ClientWidth` and `ClientHeight` instead of `Width` and `Height`, with `AutoScroll = False`: the window grows with its controls.

## Limits

- When the window keeps its size, a control tied to the right edge of a docked panel stays where the multiplication put it, because Delphi 5 docks the panel before its controls remember the size of it.
- One pixel can differ from Delphi 5: a control with a font of its own gets that font multiplied in points.
- A control of an unknown class counts as one whose height is multiplied.
- What code does with the form after loading is not known. A control whose place code sets is not named as one that leaves the window.
