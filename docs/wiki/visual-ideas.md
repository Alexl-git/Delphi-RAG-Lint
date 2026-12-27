# Letters, colours and fonts of a form

Since 2.10. Four rules of the category `visual`, without an autofix. `dfm-accelerator-twice` is **ON**, the others are **OFF**. They read the form files; no form is opened. Switch the others on with `--enable <id>` or in the
configuration:

```text
drag-lint lint-all --db App.sqlite --library-db library-Win32-D13.sqlite --enable dfm-text-low-contrast,dfm-colour-fixed
```

A wrong and a right example of each rule: `drag-lint explain <id>`.

| Rule | Severity | Reports | One finding per |
|---|---|---|---|
| `dfm-accelerator-twice` | hint | two controls in different containers answer to the same Alt key, also a form against its ancestor or its frames | control |
| `dfm-text-low-contrast` | hint | the colour of a text is close to its background (contrast below 3 : 1) | control |
| `dfm-colour-fixed` | hint | colours that do not follow the colours of Windows, with their number | form |
| `dfm-mixed-fonts` | hint | several font faces, or more than three sizes | form |

All four run in `lint-all` only: they need the ancestor forms and the frames.

## One letter, two controls

`dfm-conflicting-accelerator` (on by default) compares the controls inside one parent in one form file. `dfm-accelerator-twice` takes the rest. No pair is reported by both.

A label counts only with a `FocusControl`; `label-accelerator-without-focuscontrol` reports the others. A caption can come from the action of the control. The tabs of a page control
answer to their letter too, whichever page is open.

Silent: controls on two pages, controls that lie in one place, a control or container that code shows, hides or moves to the front, a caption that code sets, a control inside a
container whose class says nothing about pages.

## Text and background

The contrast is the one of WCAG 2.1. System colours count with the values of the standard light theme of Windows 10 and 11. A panel with a colour but without
`ParentBackground = False` can show two backgrounds, depending on the theme: then the text is reported only when it is hard to read on both.

Silent: a colour that code sets, a picture or a shape behind the text, a container of a class that can draw its own background, a caption without a letter.

White headings on `clBtnShadow` are reported: that grey has become lighter since Windows XP, and the contrast is 2.6 : 1.

## Colours and fonts per form

`dfm-colour-fixed` counts `Color` and `Font.Color` (for DevExpress controls the ones of `Style`) that are no system colours. One red warning label is enough for a finding. Use it as a
list of work before a dark theme or high contrast, not as a list of errors.

`dfm-mixed-fonts` leaves out symbol fonts and fixed-pitch fonts, and takes `Segoe UI` and `Segoe UI Semibold` as one face. A title in another face is reported, although it can be meant.

## Measured on real forms

25 sets of form files: applications, component libraries with their demos, and the forms of RAD Studio. A copy of a form counts once.

| Rule | Different findings | Sources with a finding | Read |
|---|---|---|---|
| `dfm-accelerator-twice` | 96 on 29 forms | 9 | all 96 in the list, about 20 also in the form file; none was wrong; 36 are on one dialog |
| `dfm-text-low-contrast` | 54 | 7 | all 54 true as stated; 34 are white headings on a grey bar |
| `dfm-colour-fixed` | 829 | 22 | 12, all true; whether a colour is meant the form does not say |
| `dfm-mixed-fonts` | 221 | 19 | 22, all true; in 9 of them the other font is the title |
