# Form-file data-binding rules (DFM-B)

Seven rules read the text form file (.dfm) that sits next to a unit and check how the
datasets, data sources and data-aware controls in it are wired together. They run from
`lint <unit.pas>` and `lint-all`; a unit without a sibling form is skipped. A form
saved in binary form is read as its text (2.7). Findings point at the .dfm line.

A field object is recognised inside its dataset, the form Delphi writes, and next to it with a
`DataSet` property.

## The rules
* **dfm-circular-datasource** -- MasterSource / DataSource / DataSet links lead back to
  where they started (tblA -> dsB -> tblB -> dsA -> tblA). One finding per cycle, on the
  earliest object in it.
* **dfm-duplicate-binding** -- two visible, editable controls name the same DataSource and
  DataField. Display-only controls (TDBText, labels), read-only controls, radio buttons
  and hidden controls are ignored.
* **dfm-master-without-fields** -- a dataset has MasterSource but no MasterFields, so the
  detail is not filtered. Query-like datasets (SQL, CommandText, Params, ProviderName)
  are skipped: their parameters link to the master by name.
* **dfm-control-field-type-mismatch** -- a control does not suit the persistent field it
  is bound to (a text edit on a boolean or blob field, an image on a string field ...). A memo
  suits a TBlobField, a picture combo box a number.
  Persistent fields are the field objects stored in the form file; fields created at run
  time are not seen, because a lint run has no database schema.
* **dfm-required-field-without-control** -- a persistent field with Required = True that
  no visible data-aware control edits and no code of the unit sets. A grid without explicit
  columns counts for every field of its dataset. Auto-increment, read-only, calculated and
  defaulted fields are skipped, and so is a dataset without a bound edit control (a data
  module, a grid that only shows the records).
* **dfm-hardcoded-credential** -- a password in the form file: a property such as Password
  or EncryptedPassword with a text, or `Password=..` in Params.Strings or in a connection
  string. It runs for `lint X.dfm` too.
* **disallowed-dfm-property** -- project policy. Entries are written in the dedicated
  `disallowed.dfm_properties` list of the lint config (1.67): `TButton.Cursor`,
  `*.ParentFont=False` (any class, optional value); a name that is not `Class.Property` is a
  config error. The older spelling -- a `disallowed.names` entry that starts `dfm:`
  (`dfm:TButton.Cursor`) -- keeps working; both lists are read. `reason` and `except` work as
  for the other disallowed entries. It reports only what the table lists.

  ```json
  { "disallowed": { "dfm_properties": [ { "name": "TFDConnection.Connected=True", "reason": "connect in code" } ] } }
  ```

## Defaults and fixes
There is no autofix: each finding needs a decision about the form. The defaults per rule
are listed in `drag-lint rules`.
