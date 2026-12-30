# Controls that overlap

Since 2.10. Three rules of the category `visual`, without an autofix. `dfm-label-overlap` is **ON** since 2.12, the two others are **OFF**. They read the form files; no form is opened. Switch them on with `--enable <id>` or in the
configuration, or run them alone:

```text
drag-lint lint-all --db App.sqlite --library-db library-Win32-D13.sqlite --rule dfm-label-overlap,dfm-control-overlap,dfm-controls-same-place
```

A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Severity | Reports | Runs in |
|---|---|---|---|
| `dfm-label-overlap` | hint | the text of a label or static text lies under another control or across another text | `lint-all` |
| `dfm-control-overlap` | info | two controls share a strip at their edges: 3 to 12 pixels, or up to a quarter of the smaller one | `lint-all` |
| `dfm-controls-same-place` | info | one control lies inside another one, or two share more than 80 % of their place | `lint-all` |

Before 2.10 `dfm-control-overlap` compared plain rectangles and ran in `lint` too. It is a new rule under the old name: it needs an index, and it no longer reports a deep overlap.

A finding says for both controls whether the size is fixed or comes from AutoSize, how much they share, and the cause:

```text
NameLabel (TLabel, AutoSize): 53 x 9 px of the text 'Name of the customer' lie under NameEdit (TEdit, AutoSize). Cause: text-length.
```

| Cause | Meaning |
|---|---|
| `font-size` | the overlap goes away with the font of the parent |
| `text-length` | it goes away with a short text |
| `placement` | the controls overlap whatever the text is |

## What counts

* Of a text only the drawn letters count, 2 pixels or more both ways (3 before 2.11). The empty rows above and below the letters and the empty part of a fixed label do not.
* Since 2.11 a data text (`TDBText` of fixed size) under a control with a window is reported by `dfm-label-overlap`: what it shows is not known, but its place is covered. A label
  under a data text that is not transparent is reported too.
* Since 2.11 a line of a TBevel that goes through a text is reported. The inside of a bevel is empty, so a text inside its frame is fine.
* Of a check box or radio button that lies below, only the box and its text count.
* A strip of 2 pixels is not reported: there only the borders meet. The option `smallest_overlap` changes that; 1 reports every strip, 5 only the wider ones:
  `"params": {"dfm-control-overlap": {"smallest_overlap": 5}}` in the configuration.
* Since 2.12 the conditions in the code are compared: two controls that are shown in turn (`A.Visible:= X; B.Visible:= not X`) are no finding, two that are shown together are one.
  A text that code gives a label is measured as in [dfm-text-cut](visual-cut).
* A control that also has a deep overlap is left out of `dfm-control-overlap`: two controls on one place are often shown in turn. [Form Check](form-check) names it under
  "not judged".
* Since 2.14 a DevExpress edit of one line whose form file stores no `Height` (`AutoSize`) is judged. It counts as high as its font and 8 pixels, the smallest height in 8 looks and 15 skins; the skin WXI makes it 4 pixels higher.
  An edit with a border style of its own, images or `AutoHeight` stays unknown.
* Each control has its own finding. When it covers several others, the finding names the first one and says how many more.
* A control on a panel or group box is meant to be there. A control wholly under one is reported by `dfm-controls-same-place`.
* An overlap that an ancestor form has too is reported in the ancestor only.

## When the rules are silent

* code moves or resizes one of the two controls, shows or hides one of them in a way that cannot be compared, or names it in a `with` statement; for a label or check box also when code sets its text or font, or hands it to a
  routine. Text that code writes into an edit changes nothing (before 2.11 every write kept the rule silent);
* one of them is hidden, or they are on different pages;
* both have an `Align`: the parent places them, or lays them over each other to show them in turn;
* bevels, shapes, images, tool bars, and parents that place their children themselves;
* the class of a control is not known. The usual controls of the VCL are known without a library index since 2.11, classes of other libraries are not;
* for a text: everything that keeps [dfm-text-cut](visual-cut) silent.

## Measured on real forms

25 sets of form files: applications, component libraries with their demos, and the forms of RAD Studio. A copy of a form counts once.

| Rule | Different findings | Forms | Judgement |
|---|---|---|---|
| `dfm-label-overlap` | 22 | 11 | at least 18 of 22 right and worth a change (2.12); in 3 of the others code writes another text into the label at once |
| `dfm-control-overlap` | 68 | 22 | about two of three are flaws; the others are meant (piano keys, a radio button on the edge of its panel) or cover an empty part of a panel |
| `dfm-controls-same-place` | 102 | 39 | not a flaw by itself; most are controls that nobody can see any more |

The judgement comes from the numbers in the form files; no form was started.
