unit DRagLint.FieldRepoEd.SelfTest;

{ drag-lint 1.52 -- lane TTD: the editor's --selftest (acceptance of run_fieldrepo_editor.ps1).

  Builds a fixture repository in a temp folder, opens it in the real editor window (the
  window is created but never shown), and prints one PASS / FAIL line per check, then
  "SUMMARY pass=N fail=M". Checks: the grid kind, 4 tabs, per tab the row count and column
  count (columns 40 / 12 / 6 / 3, design section 4 with ruling A4), and an edit round trip
  that must keep a trailing blank. A positive control proves the round-trip check can fail:
  before Save changes a second connection must still see the OLD value.
  1.69 TT-RECON-VIEW: the Reconcile model over a small reconcile/1 report (rows, preselect winner, not-pickable rows,
  pick / typed / bulk, the picks file text) and the Reconcile tab beside the 4 table tabs. The GUI on the launched exe
  is driven by the DLTester area v169ttreconview. }

interface

/// <summary>Runs every check and writes the report to standard output.</summary>
/// <returns>0 when no check failed, 1 otherwise (the process exit code).</returns>
function RunEditorSelfTest: Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  Winapi.Windows,
  Data.DB,
  FireDAC.Comp.Client,
  DRagLint.Core.DirWalk,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.TextBackup,
  DRagLint.FieldRepoEd.Grid,
  DRagLint.FieldRepoEd.ReconcileModel,
  DRagLint.FieldRepoEd.Form;

const
  EXPECTED_TABS = 4;
  EXPECTED_COLS: array[0..3] of Integer = (40, 12, 6, 3);
  EXPECTED_NAMES: array[0..3] of string = ('DL_FIELDS_INFO', 'DL_DATASETS_INFO',
    'DL_ENUMVALUES', 'DL_ERROR_MESSAGES');
  FIXTURE_ROWS: array[0..3] of Integer = (3, 2, 4, 1);
  EDITED_VALUE = 'edited  ';
  ORIGINAL_PREFIX = 'v_';
  { reconcile/1, cut to what the view reads: a conflict (preselect 1), a tie, a form-local row }
  RC_REPORT = '{"schema":"reconcile/1","plan":"abc123","totals":{"allRows":5},"fields":[' +
    '{"table":"T","field":"A","rows":[{"key":"T|A|DISPLAY_LABEL","property":"DISPLAY_LABEL","class":"presentation",' +
    '"status":"conflict","pickable":true,"current":null,"currentProvenance":null,"preselect":"Alpha","preselectId":1,' +
    '"why":"majority 2 of 3","silent":0,"alternatives":[{"id":1,"value":"Alpha","votes":2,"datasetVotes":2,' +
    '"gridVotes":0,"sources":[{"kind":"dataset","dfm":"C:\\x\\uRc1.dfm","form":"frm","dataset":"tblT",' +
    '"component":"tblTA","line":7}]},{"id":2,"value":"Alfa","votes":1,"datasetVotes":1,"gridVotes":0}]}]},' +
    '{"table":"T","field":"B","rows":[{"key":"T|B|DISPLAY_LABEL","property":"DISPLAY_LABEL","status":"tie",' +
    '"pickable":true,"current":null,"preselect":null,"preselectId":null,"alternatives":[{"id":1,"value":"Bee",' +
    '"votes":1},{"id":2,"value":"Beta","votes":1}]}]},' +
    '{"table":"T","field":"G","rows":[{"key":"T|G|FIELD_PROPS:Tag","property":"FIELD_PROPS:Tag","status":"formLocal",' +
    '"pickable":false,"current":null,"preselect":null,"preselectId":null,"alternatives":[{"id":1,"value":"1",' +
    '"votes":1}]}]}]}';
  RC_PICKS = '# plan abc123'#13#10'T|A|DISPLAY_LABEL'#9'preselect'#13#10'T|B|DISPLAY_LABEL'#9'=a\\b\nc'#13#10;
  RC_LONG = 401;
  RC_ROWS = 3;
  RC_DECIDE = 2;

var
  GPass: Integer;
  GFail: Integer;

procedure Check(const pName: string; pCond: Boolean; const pDetail: string = '');
begin
  if pCond then
  begin
    Inc(GPass);
    Writeln('PASS ', pName, ' ', pDetail);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, ' ', pDetail);
  end;
end;

function SqlLiteral(const pColumn: TRepoColumn; pRow: Integer): string;
begin
  Result := if pColumn.Kind = rckBoolean then IntToStr(pRow mod 2)
    else if pColumn.Kind in [rckInteger, rckSmallint, rckByte] then IntToStr(pRow)
    else QuotedStr(ORIGINAL_PREFIX + pColumn.Name + '_' + IntToStr(pRow));
end;

procedure FillFixture(const pFile: string);
var
  Conn: TFDConnection;
  Table: TRepoTable;
  Col: TRepoColumn;
  Cols, Vals: string;
  Ti, Row: Integer;
begin
  CreateRepository(pFile, 1);  { FR-MODEL: the 4-tab fixture is a schema-1 repository; the schema-2 tables are no tabs }
  Conn := OpenRepository(pFile, False);
  try
    Ti := 0;
    for Table in RepoTablesFor(1) do
    begin
      if SameText(Table.Name, REPO_META_TABLE) then
        Continue;
      for Row := 1 to FIXTURE_ROWS[Ti] do
      begin
        Cols := '';
        Vals := '';
        for Col in Table.Columns do
        begin
          Cols := Cols + IfThen(Cols = '', '', ', ') + QuoteRepoIdent(Col.Name);
          Vals := Vals + IfThen(Vals = '', '', ', ') + SqlLiteral(Col, Row);
        end;
        Conn.ExecSQL('INSERT INTO ' + QuoteRepoIdent(Table.Name) + ' (' + Cols + ') VALUES (' + Vals + ')');
      end;
      Inc(Ti);
    end;
  finally
    Conn.Free;
  end;
end;

{ First non-key string column of a table, '' when there is none. }
function FirstEditableString(const pTable: TRepoTable): string;
var
  Col: TRepoColumn;
begin
  Result := '';
  for Col in pTable.Columns do
    if (Col.Kind = rckString) and (Col.PkOrder = 0) then
      Exit(Col.Name);
end;

{ Reads one value of the first row (ORDER BY rowid) through a fresh connection. }
function ReadFirstValue(const pFile: string; const pTable, pColumn: string): string;
var
  Conn: TFDConnection;
begin
  Conn := OpenRepository(pFile, True);
  try
    Result := Conn.ExecSQLScalar('SELECT ' + QuoteRepoIdent(pColumn) + ' FROM ' +
      QuoteRepoIdent(pTable) + ' ORDER BY rowid LIMIT 1');
  finally
    Conn.Free;
  end;
end;

procedure CheckTabs(pForm: TRepoEditorForm);
var
  I: Integer;
  Tab: TRepoTab;
  Rows: Integer;
begin
  Check('tabs=' + IntToStr(pForm.TabCount), pForm.TabCount = EXPECTED_TABS, '');
  for I := 0 to pForm.TabCount - 1 do
  begin
    Tab := pForm.Tabs[I];
    Rows := RepoRowCount(pForm.Connection, Tab.Table.Name);
    Check('tab ' + IntToStr(I) + ' name', SameText(Tab.Table.Name, EXPECTED_NAMES[I]), Tab.Table.Name);
    Check(Tab.Table.Name + ' rows', (Tab.Grid.RowCount = FIXTURE_ROWS[I]) and (Rows = FIXTURE_ROWS[I]),
      Format('grid=%d repo=%d expected=%d', [Tab.Grid.RowCount, Rows, FIXTURE_ROWS[I]]));
    Check(Tab.Table.Name + ' cols', Tab.Grid.ColumnCount = EXPECTED_COLS[I],
      Format('grid=%d expected=%d', [Tab.Grid.ColumnCount, EXPECTED_COLS[I]]));
  end;
end;

procedure CheckEditRoundTrip(pForm: TRepoEditorForm; const pFile: string);
var
  Tab: TRepoTab;
  Col, Before, After: string;
begin
  Tab := pForm.Tabs[0];
  Col := FirstEditableString(Tab.Table);
  Check('edit column found', Col <> '', Col);
  Before := ReadFirstValue(pFile, Tab.Table.Name, Col);
  Tab.Query.First;
  Tab.Query.Edit;
  Tab.Query.FieldByName(Col).AsString := EDITED_VALUE;
  Tab.Query.Post;
  // Positive control: edits are cached, so a second connection must still see the old value.
  Check('edit not visible before save', ReadFirstValue(pFile, Tab.Table.Name, Col) = Before,
    '[' + Before + ']');
  pForm.SaveChanges;
  After := ReadFirstValue(pFile, Tab.Table.Name, Col);
  Check('edit saved with trailing blanks', After = EDITED_VALUE, '[' + After + ']');
  pForm.ReloadAll;
  Check('reload keeps the saved value', pForm.Tabs[0].Query.FieldByName(Col).AsString = EDITED_VALUE, '');
end;

{ REVFIX-161: a current-schema repository opens with no tab for a table the repo verbs own (DL_GRID_COLUMNS,
  DL_GRID_CONTAINERS: read-grid / write-grid placement rows) -- a hand edit there breaks the placement keys. }
procedure CheckVerbOwnedTablesHidden(const pDir: string);
var
  Form: TRepoEditorForm;
  RepoFile: string;
  I: Integer;
  Hidden: Boolean;
begin
  RepoFile := TPath.Combine(pDir, 'current.dlrepo');
  CreateRepository(RepoFile);
  Form := TRepoEditorForm.CreateEditor(nil);
  try
    Form.OpenRepo(RepoFile);
    Hidden := True;
    for I := 0 to Form.TabCount - 1 do
      if MatchText(Form.Tabs[I].Table.Name, [REPO_TABLE_GRID_COLUMNS, REPO_TABLE_GRID_CONTAINERS]) then
        Hidden := False;
    Check('schema ' + IntToStr(REPO_SCHEMA_VERSION) + ': no tab for DL_GRID_COLUMNS / DL_GRID_CONTAINERS', Hidden,
      'tabs=' + IntToStr(Form.TabCount));
  finally
    Form.Free;
  end;
end;

procedure CheckReconcileModel;
var
  Model: TReconcileModel;
begin
  Model := TReconcileModel.Create(nil);
  try
    Model.LoadReport(RC_REPORT);
    Check('reconcile: 3 rows, 2 to decide, 0 picked', (Model.RowCount = RC_ROWS) and (Model.DecideCount = RC_DECIDE)
      and (Model.PickCount = 0), Format('rows=%d decide=%d picked=%d', [Model.RowCount, Model.DecideCount,
      Model.PickCount]));
    Model.Rows.First;
    Check('reconcile: the preselect is the winner before any pick', Model.Rows.FieldByName('WINNER').AsString = 'Alpha',
      Model.Rows.FieldByName('WINNER').AsString);
    Check('reconcile: 2 alternatives of the first row, sources listed', (Model.Alts.RecordCount = 2)
      and Model.Alts.FieldByName('SOURCES').AsString.StartsWith('D uRc1.dfm frm tblT.tblTA:7'),
      Model.Alts.FieldByName('SOURCES').AsString);
    Model.Rows.Last;
    Check('reconcile: a form-local row is not pickable', not Model.PickCurrentAlternative, '');
    Model.Rows.Prior;
    Model.Alts.Last;
    Check('reconcile: picking alternative 2 of the tie', Model.PickCurrentAlternative
      and (Model.Rows.FieldByName('CHOICE').AsString = '2') and (Model.Rows.FieldByName('WINNER').AsString = 'Beta'),
      Model.Rows.FieldByName('CHOICE').AsString);
    Model.PickTypedValue('a\b'#10'c');
    Check('reconcile: a typed value is escaped for the picks file', Model.Rows.FieldByName('CHOICE').AsString = '=a\\b\nc',
      Model.Rows.FieldByName('CHOICE').AsString);
    Check('reconcile: accept all preselected takes the one open preselect', Model.AcceptAllPreselected = 1, '');
    Check('reconcile: the picks file', Model.PicksText = RC_PICKS, '[' + Model.PicksText + ']');
    Model.Rows.First;
    Model.ClearPick;
    Check('reconcile: clear pick restores the preselect winner', (Model.Rows.FieldByName('CHOICE').AsString = '')
      and (Model.Rows.FieldByName('WINNER').AsString = 'Alpha') and (Model.PickCount = 1), '');
    Check('reconcile: display text is one line, cut past 400', (ReconcileDisplayText('a'#13#10'b') = 'a\nb')
      and (Length(ReconcileDisplayText(StringOfChar('x', RC_LONG))) = RC_LONG + Length('...') - 1), '');
  finally
    Model.Free;
  end;
end;

function RunEditorSelfTest: Integer;
var
  Dir, RepoFile, BackupFile: string;
  Form: TRepoEditorForm;
begin
  GPass := 0;
  GFail := 0;
  Writeln('GRID ', RepoGridKind);
  Dir := TPath.Combine(TPath.GetTempPath, 'dl-field-repo-selftest-' + IntToStr(GetCurrentProcessId));
  CreateFolderIfMissing(Dir);
  RepoFile := TPath.Combine(Dir, 'selftest.dlrepo');
  BackupFile := TPath.Combine(Dir, 'selftest.txt');
  try
    FillFixture(RepoFile);
    Form := TRepoEditorForm.CreateEditor(nil);
    try
      Form.OpenRepo(RepoFile);
      CheckTabs(Form);
      Check('reconcile tab beside the table tabs', Form.Reconcile <> nil, '');
      CheckEditRoundTrip(Form, RepoFile);
      BackupRepository(Form.Connection, BackupFile);
      Check('backup written', TFile.Exists(BackupFile) and (TFile.GetSize(BackupFile) > 0), '');
    finally
      Form.Free;
    end;
    CheckVerbOwnedTablesHidden(Dir);
    CheckReconcileModel;
  except
    on E: Exception do
      Check('no exception', False, E.ClassName + ': ' + E.Message);
  end;
  { 1.69 INBOX3 (INBOX-test-temp-dl-folder-leak): the scratch folder goes with the run. }
  try
    TDirectory.Delete(Dir, True);
  except
    on E: Exception do
      Writeln('NOTE temp folder not deleted: ', Dir, ' -- ', E.Message);
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  Result := Ord(GFail > 0);
end;

end.
