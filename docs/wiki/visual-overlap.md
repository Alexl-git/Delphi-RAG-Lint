# Controls that overlap

Since 2.10. Three rules of the category `visual`, all **OFF** and without an autofix. They read the form files; no form is opened. Switch them on with `--enable <id>` or in the
configuration, or run them alone:

```text
drag-lint lint-all --db App.sqlite --library-db library-Win32-D13.sqlite --rule dfm-label-overlap,dfm-control-overlap,dfm-controls-same-place
```

A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Severity | Reports | Runs in |
|---|---|---|---|
| `dfm-label-overlap` | hint | the text of a label or static text lies under another control or across another text | `lint-all` |
| `dfm-control-overlap` | info | two controls share a strip of 3 to 12 pixels at their edges | `lint-all` |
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

* Of a text only the drawn letters count, 3 pixels or more both ways. The empty rows above and below the letters and the empty part of a fixed label do not.
* Of a check box or radio button that lies below, only the box and its text count.
* A strip of 2 pixels is not reported: there only the borders meet. The option `smallest_overlap` changes that; 1 reports every strip, 5 only the wider ones:
  `"params": {"dfm-control-overlap": {"smallest_overlap": 5}}` in the configuration.
* A control that also has a deep overlap is left out of `dfm-control-overlap`.
* A control on a panel or group box is meant to be there. A control wholly under one is reported by `dfm-controls-same-place`.
* An overlap that an ancestor form has too is reported in the ancestor only.

## When the rules are silent

* code moves, shows, hides or resizes one of the two controls, or hands it to a routine;
* one of them is hidden, or they are on different pages;
* both have an `Align`: the parent places them, or lays them over each other to show them in turn;
* bevels, shapes, images, tool bars, and parents that place their children themselves;
* the class of a control is not known. Without a library index that holds for nearly all of them;
* for a text: everything that keeps [dfm-text-cut](visual-cut) silent.

## Measured on real forms

25 sets of form files: applications, component libraries with their demos, and the forms of RAD Studio. A copy of a form counts once.

| Rule | Different findings | Forms | Judgement |
|---|---|---|---|
| `dfm-label-overlap` | 4 | 4 | all 4 right, too few to switch the rule on |
| `dfm-control-overlap` | 68 | 22 | about two of three are flaws; the others are meant (piano keys, a radio button on the edge of its panel) or cover an empty part of a panel |
| `dfm-controls-same-place` | 102 | 39 | not a flaw by itself; most are controls that nobody can see any more |

The judgement comes from the numbers in the form files; no form was started.
