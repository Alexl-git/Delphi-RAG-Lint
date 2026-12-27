# Form rules: the category visual

Since 2.10. The rules of the category `visual` look at what the person who uses a form meets: a text that is cut, a control that is covered, a Tab key or an
Alt+letter that does not go where the form suggests. They read the form files; no form is opened.

| Rule | Severity | Default | Reports |
|---|---|---|---|
| `dfm-text-cut` | hint | OFF | a label or static text is too small for its text ([texts that do not fit](visual-cut)) |
| `dfm-caption-cut` | hint | OFF | a button, check box, radio button or group box is too small for its caption ([texts that do not fit](visual-cut)) |
| `dfm-control-overlap` | info | OFF | a control covers a part of a sibling |
| `dfm-duplicate-tab-order` | info | ON | two siblings store the same `TabOrder` ([form-file rules](v154-dfm-form-rules)) |
| `dfm-tab-order-not-visual` | hint | OFF | the Tab key goes back up a column or back to the left in a row ([form-file rules](v154-dfm-form-rules)) |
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
