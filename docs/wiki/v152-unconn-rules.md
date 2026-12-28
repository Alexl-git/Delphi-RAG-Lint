# unconnected-control and hanging-handler (UNCONN, 1.52)

Two halves of the same mistake in a form: a control that was dropped on the form and never
wired, and a handler that was written and never bound (or lost its binding when a control was
deleted or renamed). Neither breaks the build; both mislead the next reader, and a button that
does nothing reaches the user.

`hanging-handler` is **ON** by default, `unconnected-control` is **OFF** since 2.9. Category `dead-code`, severity `warning`. They run on every
`.pas` that has a sibling `.dfm` (`lint`, `lint-all`, the IDE and VS Code). Run only them with
`drag-lint lint <file> --rule unconnected-control,hanging-handler --db <index>`; turn one off
with `"disabled": ["unconnected-control"]` in the lint config, or approve one line with a
`dl:ok` marker.

## unconnected-control

Since 2.11 a push button, a tool button, a menu item and a bar button belong to a rule of their own,
[`command-does-nothing`](ui-faults), and this rule reports the input controls only. It is silent about a memo that
shows a text of its own (`Lines.Strings`), a control that is `ReadOnly`, and a control that the form file hides or
switches off (that is `dfm-control-never-on`).

A review you wrote before 2.11 stays valid: `// dl:ok unconnected-control@<hash>` (or `// drag-lint:ignore unconnected-control`)
on the field of a button or a menu item also covers `command-does-nothing`. It is checked like every mark: with a wrong hash it is
stale, on a button that works it is unused, and a mark that names `command-does-nothing` on the same line goes first. The other way
round does not hold. A setting or a baseline that names `unconnected-control` does not cover the new rule.

What no rule reports any more, measured on 25 sets of source: of 2141 findings that `unconnected-control` had, 1021 are still its
own, 717 are findings of `command-does-nothing`, and 403 (326 different ones) are gone:

| Why it is silent now | Different findings |
|---|---|
| a bar item that no bar and no menu shows | 88 |
| a memo or rich edit with a text of its own | 62 |
| hidden in the form file | 61 |
| a button or menu item in a form where no command works: a drawing, a sample, a form wired by a framework | 58 |
| an input control that is grey, a grey menu item without a handler | 34 |
| `ReadOnly` | 12 |
| a menu item with `AutoCheck` | 1 |

Reports an input control of a class with a default event -- bar edits (TdxBarCombo, TdxBarEdit), check and radio boxes and groups, edits, memos, combos, list boxes,
spin edits, track bars, date pickers and their DevExpress `Tcx*` counterparts -- and since 1.68
list and tree views (TListView, TTreeView, TcxListView, TcxTreeView), string / draw grids,
TValueListEditor, TColorBox, TScrollBar, THotKey, TToggleSwitch, TSearchBox, TNumberBox, button groups,
the data-aware TDB* controls (TDBEdit ... TDBGrid, TDBNavigator; a DataSource / DataField wires them),
the TcxDB* editors (DataBinding wires them), TcxImageComboBox, TcxBlobEdit, TcxPopupEdit,
TcxExtLookupComboBox, TcxColorComboBox, TcxFontNameComboBox, TcxMRUEdit, TcxRichEdit, TcxSpinButton,
TcxZoomTrackBar, TcxCheckGroup, TdxBarSpinEdit, TdxBarDateCombo, TcxBarEditItem, TdxToggleSwitch -- that has

* no event bound in the form file (no `On... = Handler` line on the control),
* no `Action`, no `DataSource` / `DataField` / `DataBinding.*`, no `DropdownMenu` / `MenuItem`,
* no `ModalResult` (other than `mrNone`) and, for a TBitBtn, no `Kind`,
* no LiveBindings link naming it (`Control =`, `Component =`, `SourceComponent =`,
  `ControlComponent =` on another component),
* and no reference in code: its name occurs nowhere in the unit beyond the field declaration
  (strings count, so `FindComponent('btnOk')` is a use) and, with an index, no reference to it exists
  in any indexed file: a reference bound to its field, or an unresolved reference of that name. Reading a control's state (`chkAll.Checked`, `btnBold.Down`)
  is a reference, so such a control is connected.

* and, since 2.8, no other way in: a TUpDown does not name it in `Associate`, and the unit does not walk
  `Controls[]` / `Components[]` while asking `is` for the control's class.

The finding sits on the control's field declaration in the `.pas` (on the `.dfm` object line
when the form class has no field for it). Never reported: labels, panels, bevels, layout items
and every other passive class; a menu item with sub-items; a separator (`Caption = '-'`, tool
button `Style = tbsSeparator / tbsDivider`); an `inherited` control in a descendant form (the
ancestor owns it); controls inside an embedded frame instance.

## hanging-handler

Reports a method of the form's class that is shaped like an event handler -- it has a
`Sender: TObject` parameter, which every VCL notify, key, mouse and close event has -- when

* no `On... = <Method>` line of the unit's own form file binds it,
* its name occurs nowhere in the unit beyond its declaration and implementation header
  (a call, an assignment `X.OnClick := Method`, passing it as an argument all count),
* and, with an index, no reference of that name exists in any indexed file -- including the
  `event-binding` rows the indexer writes for every `On... =` line of every form file, so a
  handler of a base form bound only in a descendant's `.dfm` is connected.

The finding sits on the method's implementation header. A method called directly is NOT
reported: it is live code, even when its name suggests an event.

## Evidence and its limits

unconnected-control (since 1.68, G-69): the index lookup is by SYMBOL where the index can tell. A
reference the index bound to this form's field counts; a reference it bound to ANOTHER symbol -- the
same-named control of another form -- does not, so a dead `Button1` in one form is no longer hidden
when another form uses its own `Button1`. An UNRESOLVED reference of that name still counts (errs
toward silence), and when the index holds no class or field for the form the old by-name answer
stands. hanging-handler stays by NAME: the event-binding rows of form files are not bound to a
method symbol, so a homonym handler anywhere counts as a use.

What stays by design: a handler only called directly is live code and never reported; an
`inherited` control in a descendant form belongs to the ancestor's form file; controls inside an
embedded frame instance are judged by the frame's own form file; a name inside a string or a comment
of the unit counts as a use. Without an index (a
file outside every index, the fixture runs) only the unit's own text and form file are
evidence, and a control used only from another unit is reported; pass `--db` for parity with
`lint-all`.

## Fixing

No autofix: whether a dead control should be wired or deleted is a design decision. Delete the
control and its field, bind an event or an Action, or approve the line with a `dl:ok` marker
naming why (for example, a control the code finds by RTTI).

## Tests

* `tests\lint\unconnected-control.*`, `tests\lint\hanging-handler.*` (run_lint_tests): every hit
  has a silent twin.
* A regression test: the catalog rows, both fixtures, and a cross-unit
  fixture (`tests\lint\unconnected-control.xunit`) indexed into a scratch DB -- a control used
  only from another unit, a handler bound only in a descendant form file and a handler assigned
  only in another unit are silent with the index and reported without it (positive control); since
  1.68 a control whose namesake in another form (XuOther) is used stays reported with the index.
* 1.68 G-69: the single-unit fixture adds a TListView, a TDBEdit and a TcxImageComboBox hit and their
  silent twins (a list view read in code, a data-aware editor with a DataSource).
