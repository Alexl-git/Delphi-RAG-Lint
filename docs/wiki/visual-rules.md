# Form rules: the category visual

Since 2.10. The rules of the category `visual` look at what the person who uses a form meets: a text that is cut, a control that is covered, a Tab key or an
Alt+letter that does not go where the form suggests. They read the form files; no form is opened.

| Rule | Severity | Default | Reports |
|---|---|---|---|
| `dfm-text-cut` | hint | OFF | a label or static text is too small for its text, an edit or data field is lower than a line of its font, a title of a data grid is wider than its column ([texts that do not fit](visual-cut)) |
| `dfm-caption-cut` | hint | OFF | a button, check box, radio button or group box is too small for its caption ([texts that do not fit](visual-cut)) |
| `dfm-control-overlap` | info | OFF | two controls share a narrow strip ([controls on top of each other](visual-overlap)) |
| `dfm-label-overlap` | hint | ON | the text of a label lies under another control ([controls on top of each other](visual-overlap)) |
| `dfm-controls-same-place` | info | OFF | a control lies inside another or in its place ([controls on top of each other](visual-overlap)) |
| `dfm-control-outside-parent` | hint | ON | a control reaches past the edge of its parent, or a button is cut off at the border of a resizable window on Windows 10 and 11 ([controls outside their parent](visual-outside)) |
| `dfm-control-cut-at-open` | hint | ON | a control ends outside its parent at the size the window opens with; the user sees all of it only in a larger window ([cut when the window opens](visual-outside#cut-when-the-window-opens)) |
| `dfm-scaled-at-load` | warning, error | OFF | Delphi 5 multiplies the controls at loading, because `TextHeight` does not fit the font ([forms that Delphi multiplies](visual-scaled-at-load)) |
| `dfm-accelerator-twice` | hint | ON | one Alt+letter for two controls in different containers ([letters, colours and fonts](visual-ideas)) |
| `dfm-text-low-contrast` | hint | ON | the colour of a text is close to its background ([letters, colours and fonts](visual-ideas)) |
| `dfm-colour-fixed` | hint | OFF | black, white or a grey for which a system colour exists ([colours for light and dark](visual-colours)) |
| `dfm-colour-half-pair` | hint | ON | a fixed background without a fixed text colour, or the reverse ([colours for light and dark](visual-colours)) |
| `dfm-colour-pair-mixed` | hint | OFF | two system colours of different pairs ([colours for light and dark](visual-colours)) |
| `dfm-colour-ignored-by-style` | hint | OFF | a colour that a VCL style of the program hides ([colours for light and dark](visual-colours)) |
| `dfm-skin-differs` | hint | OFF | a DevExpress control with another skin than the skin controller ([colours for light and dark](visual-colours)) |
| `colour-fixed-in-code` | hint | OFF | code gives a control a fixed colour ([colours for light and dark](visual-colours)) |
| `paint-colour-half-pair` | hint | OFF | an owner-draw handler sets one of two colours ([colours for light and dark](visual-colours)) |
| `paint-colour-not-styled` | hint | OFF | painting with `clWindow` in a program with a VCL style ([colours for light and dark](visual-colours)) |
| `dfm-mixed-fonts` | hint | OFF | several fonts or sizes on one form ([letters, colours and fonts](visual-ideas)) |
| `font-too-small-to-read`, `font-size-not-in-font`, `font-not-made-for-size`, `font-not-on-this-pc` | hint | OFF | letters lower than those of Tahoma 8, sizes a font does not have, fonts that are missing here ([fonts too small to read](font-sizes)) |
| `dfm-dialog-position` | hint | ON | a dialog opens where it stood in the designer ([captions, shortcuts, dialogs, messages](ui-wording-layout)) |
| `dfm-window-too-big` | hint | OFF | a window of fixed size does not fit on a small screen ([captions, shortcuts, dialogs, messages](ui-wording-layout)) |
| `dfm-tabs-single` | hint | OFF | a page control with one tab ([captions, shortcuts, dialogs, messages](ui-wording-layout)) |
| `dfm-command-no-ellipsis`, `dfm-ellipsis-dots` | hint | OFF | the three dots of a caption are missing or are not three ([captions, shortcuts, dialogs, messages](ui-wording-layout)) |
| `dfm-shortcut-alt-letter`, `dfm-shortcut-known-key` | hint | OFF | a shortcut takes a key that has another meaning ([captions, shortcuts, dialogs, messages](ui-wording-layout)) |
| `dfm-hint-too-long` | hint | OFF | a hint is hidden before it is read ([captions, shortcuts, dialogs, messages](ui-wording-layout)) |
| `dfm-radio-count` | hint | OFF | one radio button, or more than seven ([captions, shortcuts, dialogs, messages](ui-wording-layout)) |
| `msg-wording`, `msg-icon` | hint | OFF | a message shouts or frightens, or its icon contradicts it ([captions, shortcuts, dialogs, messages](ui-wording-layout)) |
| `dfm-dialog-no-escape`, `dfm-dialog-no-default`, `dfm-default-twice`, `dfm-destructive-default` | hint | ON, ON, OFF, OFF | Enter and Esc in a dialog ([rules from the UI guidelines](ui-guideline-rules)) |
| `dfm-button-order`, `dfm-button-heights` | hint | OFF | the row of buttons of a dialog ([rules from the UI guidelines](ui-guideline-rules)) |
| `dfm-icon-button-no-hint`, `dfm-access-key-missing`, `dfm-input-no-label`, `dfm-tabstop-off`, `dfm-shortcut-ctrl-alt` | hint | ON, ON, OFF, OFF, OFF | hints, labels and keys ([rules from the UI guidelines](ui-guideline-rules)) |
| `dfm-submenu-ellipsis`, `dfm-radio-none-selected`, `dfm-target-too-small`, `dfm-font-too-small` | hint | OFF | menus, choices and sizes ([rules from the UI guidelines](ui-guideline-rules)) |
| `msg-destructive-default`, `msg-ok-cancel-question`, `msg-question-buttons` | hint | ON, ON, OFF | the buttons of message boxes ([rules from the UI guidelines](ui-guideline-rules)) |
| `dfm-control-never-on`, `dfm-default-caption`, `dfm-resize-leaves-empty` | hint | ON | a control nobody can use, a text of the designer, a window that grows around a small list ([faults the user meets](ui-faults)) |
| `dfm-button-wrong-result`, `dfm-form-off-screen` | warning | OFF | Cancel that answers OK, a form saved beside the screen ([faults the user meets](ui-faults)) |
| `dfm-command-text-twice`, `dfm-form-not-scaled` | hint | OFF | the same text for two commands, one form that does not scale ([faults the user meets](ui-faults)) |
| `message-box-in-loop`, `date-order-fixed-on-screen`, `ampersand-in-caption` | hint | ON, ON, OFF | what the code shows to the user ([faults the user meets](ui-faults)) |
| `devexpress-with-vcl-style` | hint | OFF | a VCL style in a program with DevExpress controls ([rules from the UI guidelines](ui-guideline-rules)) |
| `dfm-duplicate-tab-order` | info | ON | two siblings store the same `TabOrder` ([form-file rules](v154-dfm-form-rules)) |
| `dfm-tab-order-not-visual` | hint | ON | the Tab key goes back up a column or back to the left in a row ([form-file rules](v154-dfm-form-rules)) |
| `label-accelerator-without-focuscontrol` | info | ON | a label shows an Alt+letter and has no `FocusControl` |

A wrong and a right example of each rule: `drag-lint explain <id>`. The list the program itself knows: `drag-lint rules --category visual`.

## Moved from bug-patterns

The overlap, Tab order and label rules were in `bug-patterns` up to 2.9. Their ids and their defaults did not change, so a configuration file and a `dl:ok` marker
that names one of them works as before. A configuration names rules, not categories: where all of `bug-patterns` was switched off on the options page, the file
holds the ids of that time and these rules stay off. A category that is switched off today holds the rules it has today, so switching off `bug-patterns` now
leaves these rules as they are; switch off `visual` as well.

## Related rules in other categories

These also concern forms, but they are about the code, the machine or the structure, so they stay where they are:

| Rule | Category | About |
|---|---|---|
| `control-fixed-bounds` | platform | code that sets a fixed size or position |
| `font-*` | platform, policy | fonts that a machine may not have, or that a project does not want |
| `dfm-god-handler` | structure | one handler for too many controls |
