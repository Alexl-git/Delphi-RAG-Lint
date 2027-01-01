# Write the field repository into a form

```
drag-lint repo write-dfm --dfm <file.dfm>[;...] [--dataset <Name> [--names <FIELD,...>|all]] --direction repo-to-dfm
                         (--repo | --project) [--apply | --select <id file>] [--dry-run] [--json]
```

Prints the change set that brings the persistent fields of a form in line with the repository. Nothing is written
without `--apply` (the checked changes) or `--select` (exactly the ids in the file). The direction is required. The
repository is only read. Every changed file gets a backup beside it: `<file>.before-write-dfm-<yyyymmdd-hhnnss>`.

**The plan id.** The dry run ends its list with a line `# plan <id>`: a hash of every form and unit it read, of the
repository and of the change list. Ids mean something only in that plan, so a `--select` file must hold that line:

```
# plan 3f0c9a51b7e2d684
6
9
```

Without the line nothing is written (exit 2). When a form, its unit, the repository, `--dataset` or `--names` changed
since, the id no longer fits and nothing is written (exit 1): run the dry run again. `all` in the file takes every
change that is not blocked, removed fields included. Plain `--apply` needs no plan id.

| Change | From | Default |
|---|---|---|
| DisplayLabel, DisplayFormat, EditFormat, DisplayWidth, Alignment | the column of that name; a value the repository does not hold changes nothing | checked |
| Visible | `VISIBLE`; hiding a field is unchecked. In a repository made with 2.13.1 or later a hidden field is one that a form or a person hid, and showing a field the form hides is offered unchecked, for a row that has other display values; in an older one the False of a row nobody edited is ignored | see left |
| Size of a string column | `CHAR_LENGTH` (not for BDE datasets under `fieldrepo.bde` readonly / none) | checked |
| KeyFields, LookupDataSet, LookupKeyFields, LookupResultField | `SOURCEKEY`, `DESTTABLE`, `DESTKEY` (empty = the primary key), `DESTVALUE`, as the names the datasets use; BLOCKED while the table of the current lookup dataset is not known | checked |
| Expression of an aggregate field | `CALC_BODY` | checked |
| FieldKind | `FIELD_KIND`; data, calc and internal-calc only | unchecked |
| a new persistent field (`--names`) | class from the Firebird type (in a FireDAC dataset see [Field classes](#field-classes-in-a-firedac-dataset)), or from `FIELD_AS_TYPE` and `VAR_TYPE` for a field that is no column (a calculated `TCurrencyField` comes back as one, 2.13.1) | checked; unchecked for the first persistent field of a dataset |
| another class for a field that is there (2.14) | a class that write-dfm wrote before 2.14 and FireDAC refuses, see [Field classes](#field-classes-in-a-firedac-dataset) | unchecked |
| a removed persistent field (`--names`) | not in the selection | unchecked |
| a removed grid / layout item | bound to a removed field (see below) | unchecked; the field's removal needs it |
| a new `OnCalcFields` handler (2.9) | `CALC_BODY` of the calculated fields, when the dataset assigns none | unchecked |
| a new event handler | `ONGETTEXT_BODY`, `ONSETTEXT_BODY`, `ONVALIDATE_BODY`, `ONCHANGE_BODY` of a field the form has or the selection adds, when the DFM assigns no handler | unchecked |
| a new grid column | a graphical row (`FIELD_KIND` 10) of the dataset's table whose column the form lacks | unchecked |
| a new grid-column handler | `GRID_DISPLAYTEXT_BODY`, `GRID_DRAWCELL_BODY` of that row | unchecked; needs its column |

## Field classes in a FireDAC dataset

FireDAC compares the class of a persistent field with the type it reads from the database. A wrong class compiles, and the program
stops when the dataset is opened: `Type mismatch for field 'PRICE', expecting: BCD actual: FMTBcd`. Since 2.14 a new field of a
`TFDQuery`, `TFDTable`, `TFDStoredProc` or `TFDMemTable` gets

1. the class a form states, when `repo read-dfm` has stored one (see [Read a form](repo-read-dfm)), else
2. the class FireDAC gives the column when `FormatOptions` has its default values:

| Column | Class |
|---|---|
| `NUMERIC` / `DECIMAL`, up to 9 digits, 1 to 4 decimals | `TCurrencyField` (it has no Size) |
| `NUMERIC` / `DECIMAL`, 10 to 18 digits, exactly 4 decimals | `TBCDField`, Size 4 |
| `NUMERIC` / `DECIMAL` with any other number of decimals, or with more than 18 digits; `INT128`, `DECFLOAT` | `TFMTBCDField` |
| the same without decimals, up to 4 / 9 / 18 digits | `TSmallintField` / `TIntegerField` / `TLargeintField` |
| `TIME`, `TIME WITH TIME ZONE` | `TTimeField` |
| `TIMESTAMP` / `TIMESTAMP WITH TIME ZONE` | `TSQLTimeStampField` / `TSQLTimeStampOffsetField` |
| `CHAR` / `VARCHAR`, text blob | see the next table |
| `CHAR` / `VARCHAR` in `OCTETS` | `TBytesField` / `TVarBytesField` with the length of the column |

A class of your own, `TMyQuery = class(TFDQuery)`, counts as a FireDAC dataset when the index of the project knows it (a `_D-RAG` folder at or above
the form or the repository, or `--project`); without an index such a dataset gets the classes of the older version.

**Text columns and the character set of the connection.** FireDAC compares the class of a `CHAR` or `VARCHAR` field too, and which one it
wants depends on the `CharacterSet` of the `TFDConnection`. The same form opens with one connection and stops with another.

| Column | Connection without CharacterSet, or `NONE` | `UTF8`, `UNICODE_FSS` | any other, for example `WIN1252` |
|---|---|---|---|
| `CHAR` / `VARCHAR` in `UTF8`, `UNICODE_FSS` | `TWideStringField` | `TWideStringField` | `TStringField` |
| `CHAR` / `VARCHAR` in `NONE` | `TStringField` | `TStringField` | `TStringField` |
| `CHAR` / `VARCHAR` in another character set | `TStringField` | `TWideStringField` | `TStringField` |
| text blob (FireDAC opens both memo classes) | `TMemoField` | `TWideMemoField` | `TMemoField` |

`write-dfm` takes the character set from

1. `--charset <name|none>`, else
2. the connection the dataset names in the DFM (`Connection = conMain` or `Connection = dmMain.conMain`): the `CharacterSet` line in the
   `Params` of that `TFDConnection`, in the form, a form it inherits from, or the data module.

A connection without that line can get one at run time, so the character set counts as not known. It does too when the unit of the form
or of the data module names `CharacterSet`. Then new text fields get the class they got before 2.14 (as the first string field of the
dataset, else by the character set of the domain), text fields that are there are not checked, and one warning says why and how to state
it. With a known character set a string field FireDAC would refuse is named and offered like the classes below, unchecked.

The tables are measured with Firebird 4.0, SQL dialect 3 and the 64-bit driver, not derived. BDE, ADO and other datasets keep the
classes they had, and so do lookup fields, which FireDAC does not compare.

**Forms written before 2.14.** Up to 2.13.1 `write-dfm` gave every column with 1 to 4 decimals a `TBCDField`. It never changed a field
that was there. For such a field of a FireDAC query or table `write-dfm` now prints a warning with the fields and offers the right class, unchecked:

```
[3] update uOrders.dfm qOrdersPRICE class: TBCDField -> TFMTBCDField
  (unchecked)
```

Put the ids into a `--select` file. The form, the declaration in the unit and the properties the new class does not have (the Size of
a `TCurrencyField`) are changed together. Leave them when the form opens: with `FormatOptions` that map the types (`MapRules`,
`MaxBcdPrecision`, `MaxBcdScale`) the class of the form is right. `repo read-dfm` can store it then, so that new fields get it too.

**Visible in a repository older than 2.13.1.** The schema import (`repo seed-fb`, `repo refresh-schema`) wrote `VISIBLE` False into every new row there, so a
hidden field cannot be told from one nobody looked at. Nothing is converted, because a value set by hand could be lost, and
everything works as before: `--apply` hides nothing, and a field that is added comes visible. To hide it:

1. Add the field (`--names ... --apply`).
2. Run `repo write-dfm` once more without `--apply`. It lists `Visible: True -> False` with `(unchecked)` for each such field.
3. Put the `# plan` line and the ids of the fields you want hidden into a file and run it with `--select <file>`.

Leave the lines of the fields that should stay visible. Reading the forms again does not change this. A repository made with 2.13.1
does it by itself; make a new one only when nothing was entered into the old one by hand.
**Adding and removing fields.** `--names` is the field selection of one dataset: field names, or `all`. A calculated
field pulls in the fields it uses, a lookup its key. The component is named dataset + field; a name the form has or its
unit declares gets a number. A name that the code of the unit only uses (the field was lost, its code was not) is the name
the field gets (2.0; not in an inherited form, where the ancestor may have it). A new field is written as the IDE would write it, and declared in
the form class of the unit beside the DFM: without that declaration the form compiles and then fails to load. A new
aggregate field is not `Active`: the repository does not hold that. A dataset without persistent fields makes its fields
at run time; with the first persistent field only persistent fields exist, so these changes are unchecked and a warning
says so.

**Conditional compilation.** The declaration goes beside its neighbours, but never inside an `{$IFDEF}` (or other
conditional) that does not hold the whole published section, and never inside a comment. When no such place exists, or
the class is declared twice, the change is blocked.

**Lookups.** A lookup keeps its dataset while the table of that dataset is not known (a join, an inherited table, a
data module of another folder): the whole wiring is blocked with the reason. A dataset inside a frame, one whose SQL has
parameters and one that is bound to a master are no targets. Neither is one whose DFM does not show that it holds every
row of its table: no SELECT in the DFM (SQL set in code, a memory table; but a memory table the repository names as the lookup table is one,
see [lookup caches](repo-lookup-caches.md)), a SELECT over more than that table, one that
is not understood, one with macros or with `WHERE`, `HAVING`, `FIRST`, `SKIP`, `ROWS`, `FETCH` or `OFFSET`,
`Filtered = True`, an inherited dataset. A lookup that already uses such a dataset keeps it; its other wiring changes are
unchecked and a warning gives the reason. Code that replaces the SQL of the DFM is not searched. A lookup that gets
another dataset gets all four properties; an inherited one too, where its form states only `LookupDataSet`. A part that
the repository does not hold blocks the wiring. `LookupDataSet`, `KeyFields`, `LookupKeyFields` and `LookupResultField` of one field are one wiring: one blocked
part blocks all, and `--select` refuses a part without the others and names the missing ids.

**New event handlers (1.55).** When the repository holds code for a field event and the field has no handler, one change creates it: `OnGetText = <Dataset><Field>GetText` in the DFM (the dataset component name, the field name, the event without `On`), `procedure <Name>(Sender: TField; ...);` after the component declarations of the form class, and the method before `initialization` / `finalization` / `end.`: a DLFR region with the stored code, its `{{FIELD}}` macros expanded, exactly as `repo gen-handlers` writes it, so a later `gen-handlers` run finds it unchanged. The change is unchecked: it writes code. A field the selection adds brings its events; their changes need its insert. BLOCKED: no unit, a name the unit already has, a macro the dataset cannot resolve, no line of its own outside a conditional. A handler the DFM already assigns is `gen-handlers`' job.

**A missing OnCalcFields (2.9).** When a dataset has no `OnCalcFields` and the repository holds the code of its calculated fields, one unchecked change creates it: `OnCalcFields = <Dataset>CalcFields`, the declaration, and the method with one block per field, as `repo gen-handlers` writes it. BLOCKED on an inherited dataset: its ancestor may have a handler that this one would replace. To bring all events of one form into several others, use [[repo-sync-events]].

**Removing a field takes its grid items (1.55).** A DevExpress item bound to the removed field -- a grid column, card row, layout-view item or tree-list column whose `DataBinding.FieldName` is the field, inside a view or tree list whose `DataController.DataSource` is a data source of the dataset -- is removed with it: an unchecked delete of its own (block and declaration), which the field's removal needs; `--select` refuses the field without them. An item that another property of the DFM names (a footer summary's `Column`) or that the code of the unit uses is BLOCKED, and the field with it. Every other binding still blocks the field.

**Grid columns that are not fields (1.55).** A graphical row (`FIELD_KIND` 10) is a grid column drawn by events, not a
field. When the form has no column for it -- no column of a `TcxGridDBTableView` of the dataset whose
`DataBinding.FieldName` is the row's `FIELD_NAME` or whose name is the one it would get -- one change adds
`object <Name>: TcxGridDBColumn` with `Caption = DISPLAY_LABEL` (when there is one) and
`DataBinding.FieldName = '<FIELD_NAME>'` (no field of that name exists: the column is unbound, `repo read-dfm` finds its row again by the name),
declared in the form class beside its neighbours. Where it goes: the view, name and `COLUMN_INDEX` of the
`DL_GRID_COLUMNS` rows of this form for the row's table and field; without one, the only `TcxGridDBTableView` whose
`DataController.DataSource` is a data source of the dataset, as `<View><FIELD_NAME>`, after its last column. Two such
views and no row: a warning names them and nothing is written. `GRID_DISPLAYTEXT_BODY` / `GRID_DRAWCELL_BODY` become
`OnGetDisplayText = <Column>GetDisplayText` / `OnCustomDrawCell = <Column>CustomDrawCell` handlers made as above (a DLFR
region, macros expanded), each a change of its own that needs the column.

These changes are always **unchecked**: they are usually the user's own decision, so the dry run shows them and only
their ids in a `--select` file write them (the second confirmation); `--apply` never does. BLOCKED: a name the form or
the unit already has, an inherited view, a unit that does not use `cxGridDBTableView` (the column),
`cxGridCustomTableView` (both handlers) or `cxGraphics` (`OnCustomDrawCell`). The editor properties of an image,
check-box or button column are not in the repository and are not written.

**What is never written:** calc code, the code of a handler the DFM already assigns, the editor properties of a grid column, fields that are only
overridden in an inherited form, datasets whose table the DFM does not state.

**BLOCKED**, with the reason: a property the field class does not have; a class, length or lookup dataset the repository or
the form does not settle; a column the SELECT does not return; a new calculated field that reads a blocked field (2.13.1); a new field in an inherited
dataset; on a BDE dataset (TTable, TQuery, TStoredProc, TBDE*) under the project setting `fieldrepo.bde` = `readonly` / `none` (see [[project-settings]]; default `full` = as any dataset; the plan names the policy and the folder it came from, text and `--json` `bde`; a descendant of a BDE class in the project index counts, 1.55) every field insert, field deletion, new event handler and grid / layout item removal and every new grid column (`BDE dataset: read only (project policy)` / `BDE not allowed in this project`); a unit that is missing, does not declare the form class or does not use Data.DB; a removed field that the
form or its unit still needs. "Needs" is wide: the component, or the field name as a word of any string of the DFM
(`DataField`, `DataBinding.FieldName`, `KeyFields`, `LookupResultField`, `MasterFields`, `IndexFieldNames`, an
expression or filter, a SQL parameter; captions and hints do not count), or as a word of a string in the unit that is a reference (an argument of `FieldByName` / `FindField` / `Locate` / `Lookup`, an expression walked whole (`Format(...)`, a concatenation, `DataSet['X']`, a unit constant given to `FieldByName`, 1.55), an index of `FieldValues[...]`, a value given to `Filter`, `IndexFieldNames`, `MasterFields`, `KeyFields`, `LookupKeyFields`, `LookupResultField`, `ListField`, `DataField`, `FieldName` or `Sort`, a `:parameter` of `SQL.Add` / `SQL.Text`; 1.55: a message or a log line that happens to have the word does not count). A control of
another dataset that binds the same name counts too. Letters outside ASCII are compared as the code page of each file reads them, and a string
written with character numbers (`'GR'#214'SSE'`) counts as its text (2.18). Where the code page of the form or of the unit is not known for
certain, a name that differs only in such letters blocks the removal too. A selection that deletes a field and also makes the form name it is
refused (exit 2). Other forms and units are not searched.

**Safety.** Every byte outside a change stays the same: encoding, line ends, indentation, hand formatting. A
binary DFM is refused, and so is one that Delphi cannot convert. The result is converted to binary and read back before
anything is written; a file that changed since it was read, or cannot be opened for writing, stops the whole run. Each
file is replaced by a complete new one; when that fails for one file, those before it get their old bytes back and the
message names the backups. A replacement that loses the file makes it again from the old bytes. A form that is open in the IDE is not detected: save and close it first.

**When the process or the machine stops in the middle.** The backups of all files exist before the first file is
replaced; then each form is replaced before its unit. A stop between the two leaves a new DFM with the old unit: a new
field has no declaration yet (the form compiles and fails to load), a removed field is still declared (harmless). No file
is ever half written. `write-dfm` does not repair this: copy the two backups of the run (same time stamp) over the form
and its unit, and run it again. The form comes first because the plan is made from it: after a stop the form never lacks
a field that the unit has got. A `*.write-dfm-new` or `*.write-dfm-old` file beside a missing form or unit is its new or
its old text; beside an existing one it can be deleted.

Exit code: 0 ok (also a dry run), 1 a failure (also a plan id that no longer fits), 2 a usage error (also a selected change without the one it needs).
