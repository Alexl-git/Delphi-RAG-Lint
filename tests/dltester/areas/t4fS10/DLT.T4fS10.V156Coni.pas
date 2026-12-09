unit DLT.T4fS10.V156Coni;

/// <summary>Twin of run_v156_CONI.ps1: 1.56 lane CON-I -- `index --project` copies the configured field repository into the project index (repo_copy, concept_fields, concept_texts) and derives the project's own caption texts and field links (concept_texts place = project, concept_links): copy / repository texts / field facts / display labels / grid captions / links / one resolver for DFM and index / FTS / unchanged and changed repository / derived refresh / code links / removed, unreadable and missing repository / no extraction change (I1-I16).</summary>
/// <remarks>Twin of run_v156_CONI.ps1, check for check (42 checks, I1a-I16). Fixture tests\fixtures\v156\CONCEPT\app is copied to a scratch folder (twice: with and without the repository config); the repository is built with `repo restore`; the private engine is spawned and `sql --json` rows are read positionally. I12: when this build's indexer filled no call_literal_args rows for FieldByName / FindField the twin seeds the same four rows the runner seeds (FireDAC SQLite instead of DlSqlite.ps1, on the scratch DB only). Never touches a real DB.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_CONI.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10V156ConiTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ConiCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  NoVal = '<none>';
  NoNum = -2147483000;

type
  TRows = TArray<TArray<string>>;

  { One engine run: exit code and the merged output (the runner's 2>&1, LF line ends). }
  TRunRes = record
    Code: Integer;
    Out: string;
  end;

  { One sql --json document: column names and positional rows (JSON null reads <null>). }
  TTable = record
    Cols: TArray<string>;
    Rows: TRows;
    { Value of a column in a row; NoVal when there is no such row or column. }
    function Cell(pRow: Integer; const pCol: string): string;
    { First row where a column equals pValue (case-insensitive, PowerShell -eq); -1 when none. }
    function Find(const pCol, pValue: string): Integer;
  end;

  { The runner's helpers over one scratch tree. }
  TCx = record
    Eng, Work: string;
    function Run(const pArgs: array of string): TRunRes;
    function Sql(const pDb, pQuery: string): TTable;
    function One(const pDb, pQuery: string): string;
    function Index(const pProj, pDb: string): TRunRes;
  end;

function TTable.Cell(pRow: Integer; const pCol: string): string;
begin
  Result:= NoVal;
  if (pRow < 0) or (pRow > High(Rows)) then Exit;
  for var I: Integer:= 0 to High(Cols) do
    if SameText(Cols[I], pCol) and (I <= High(Rows[pRow])) then Exit(Rows[pRow][I]);
end;

function TTable.Find(const pCol, pValue: string): Integer;
begin
  Result:= -1;
  for var R: Integer:= 0 to High(Rows) do
    if SameText(Cell(R, pCol), pValue) then Exit(R);
end;

function Num(const pS: string): Integer;
begin
  Result:= StrToIntDef(pS, NoNum);
end;

{ PowerShell -eq on strings: case-insensitive. }
function Eq(const pA, pB: string): Boolean;
begin
  Result:= SameText(pA, pB);
end;

function Merge(const pR: TDLProcResult): TRunRes;
begin
  Result.Code:= pR.ExitCode;
  var O: string:= pR.StdOut;
  if (O <> '') and not O.EndsWith(#10) then O:= O + #10;
  Result.Out:= (O + pR.StdErr).Replace(#13#10, #10);
end;

function TCx.Run(const pArgs: array of string): TRunRes;
begin
  Result:= Merge(TDLProcess.Run(Eng, pArgs, Work));
end;

function TCx.Sql(const pDb, pQuery: string): TTable;
begin
  Result.Cols:= nil;
  Result.Rows:= nil;
  var R: TDLProcResult:= TDLProcess.Run(Eng, ['sql', '--query', pQuery, '--db', pDb, '--json'], Work);
  if (R.ExitCode <> 0) or (Trim(R.StdOut) = '') then Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    if (J is not TJSONObject) then Exit;
    var Cs: TJSONValue:= TJSONObject(J).GetValue('columns');
    if Cs is TJSONArray then
      for var C: TJSONValue in TJSONArray(Cs) do
        Result.Cols:= Result.Cols + [(if C is TJSONObject then TJSONObject(C).GetValue('name').Value else C.Value)];
    var Rs: TJSONValue:= TJSONObject(J).GetValue('rows');
    if Rs is TJSONArray then
      for var Row: TJSONValue in TJSONArray(Rs) do
      begin
        var Vals: TArray<string>:= nil;
        if Row is TJSONArray then
          for var V: TJSONValue in TJSONArray(Row) do
            Vals:= Vals + [(if V is TJSONNull then '<null>' else V.Value)];
        Result.Rows:= Result.Rows + [Vals];
      end;
  finally
    J.Free;
  end;
end;

function TCx.One(const pDb, pQuery: string): string;
begin
  var T: TTable:= Sql(pDb, pQuery);
  Result:= (if (Length(T.Rows) > 0) and (Length(T.Rows[0]) > 0) then T.Rows[0][0] else NoVal);
end;

function TCx.Index(const pProj, pDb: string): TRunRes;
begin
  Result:= Run(['index', '--project', TPath.Combine(pProj, 'App.dproj'), '--db', pDb]);
end;

function Matches(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roMultiLine, roIgnoreCase]);
end;

{ The runner's HasText: exactly one row of the kind / table / field with the case-sensitive text. }
function HasText(const pT: TTable; const pKind, pTable, pField, pText: string): Boolean;
begin
  var N: Integer:= 0;
  for var R: Integer:= 0 to High(pT.Rows) do
    if Eq(pT.Cell(R, 'text_kind'), pKind) and Eq(pT.Cell(R, 'table_name'), pTable) and Eq(pT.Cell(R, 'field_name'), pField) and SameStr(pT.Cell(R, 'text'), pText) then Inc(N);
  Result:= N = 1;
end;

{ The runner's `Select-Object -Last n` of the output lines. }
function Tail(const pText: string; pN: Integer): string;
begin
  var L: TArray<string>:= pText.Split([#10]);
  Result:= '';
  for var I: Integer:= Max(0, Length(L) - pN) to High(L) do Result:= Result + L[I] + #10;
end;

procedure Edit(const pFile, pOld, pNew: string);
begin
  var T: string:= TFile.ReadAllText(pFile);
  if not T.Contains(pOld) then raise EInOutError.Create('fixture text not found in ' + pFile + ': ' + pOld);
  TFile.WriteAllText(pFile, T.Replace(pOld, pNew), TEncoding.ASCII);
end;

{ The runner's I12 seed: the four call_literal_args rows (FireDAC on the scratch DB). }
procedure SeedLiteralArgs(const pCx: TCx; const pDb: string);
  function IdOrNull(const pQuery: string): string;
  begin
    Result:= pCx.One(pDb, pQuery);
    if Result = NoVal then Result:= 'NULL';
  end;
type
  TSeedRow = array[0..12] of string;
const
  SeedRows: array[0..3] of TSeedRow = (
    ('umain.pas', '0', 'CustomerNameChanged', '40', '24', 'FieldByName', 'qryCustomers', '0', '1', '40', '36', 'string', 'NAME'),
    ('umain.pas', '1', 'CustomerNameChanged', '42', '26', 'FindField', 'Self.tblSuppliers', '0', '1', '42', '36', 'string', 'NAME'),
    ('umain.pas', '2', 'CustomerNameChanged', '43', '5', 'Locate', 'qryCustomers', '0', '3', '43', '12', 'string', 'NAME'),
    ('utools.pas', '0', 'CopyName', '13', '7', 'FieldByName', 'pDs', '0', '1', '13', '19', 'string', 'NAME'));
begin
  var Stmts: TArray<string>:= nil;
  for var I: Integer:= 0 to High(SeedRows) do
  begin
    var S: TSeedRow:= SeedRows[I];
    var FileId: string:= IdOrNull('SELECT id FROM files WHERE lower(path) LIKE ''%' + S[0] + '''');
    var SymId: string:= IdOrNull('SELECT id FROM symbols WHERE name = ''' + S[2] + ''' AND kind IN (''method'', ''procedure'', ''function'') ORDER BY id');
    Stmts:= Stmts + ['INSERT INTO call_literal_args (file_id, ordinal, symbol_id, call_line, call_col, callee_name, receiver_text, arg_index, arg_count, lit_line, lit_col, lit_kind, value) VALUES (' +  // dl:ok sql-injection-concat@6ac6 -- REVIEWED 2026-12-09 DTEST4F: scratch fixture DB of the twin, statements built from constants of the runner own seed rows
      FileId + ', ' + S[1] + ', ' + SymId + ', ' + S[3] + ', ' + S[4] + ', ''' + S[5] + ''', ''' + S[6] + ''', ' + S[7] + ', ' + S[8] + ', ' + S[9] + ', ' + S[10] + ', ''' + S[11] + ''', ''' + S[12] + ''')'];
  end;
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDb;
    C.LoginPrompt:= False;
    C.Open;
    for var St: string in Stmts do C.ExecSQL(St);
    C.Close;
  finally
    C.Free;
  end;
end;

procedure TDLT4fS10V156ConiTest.SetupFixture;  // dl:ok cognitive-complexity@3ee5, cyclomatic-complexity@b285 -- REVIEWED 2026-12-09 DTEST4F: one transcribed runner script (one sequential setup, one recorded check per runner label); splitting it would separate the checks from the state they read
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fS10-coni');
  try
    var Cx: TCx;
    Cx.Eng:= TT3.Exe;
    Cx.Work:= Fx.Work;
    const FixRel = 'tests\fixtures\v156\CONCEPT\app';
    var App: string:= Fx.P('app');
    var Nor: string:= Fx.P('norepo');
    Fx.CopyFixture(FixRel, 'app');
    Fx.CopyFixture(FixRel, 'norepo');
    var Cfg: string:= TPath.Combine(App, '_D-RAG\drag-lint-project.json');
    var CfgText: string:= TFile.ReadAllText(Cfg);
    TFile.WriteAllText(TPath.Combine(Nor, '_D-RAG\drag-lint-project.json'), '{ }'#13#10, TEncoding.ASCII);
    var Backup: string:= TPath.Combine(App, 'repo\App.txt');
    var DlRepo: string:= TPath.Combine(App, 'repo\App.dlrepo');
    var RR: TRunRes:= Cx.Run(['repo', 'restore', '--in', Backup, '--repo', DlRepo]);
    if RR.Code <> 0 then raise EInOutError.Create('FATAL: repo restore failed: ' + RR.Out);
    var Db: string:= TT4fDb.Guard(Fx.P('app.sqlite'));
    var NDb: string:= TT4fDb.Guard(Fx.P('norepo.sqlite'));

    // ---- I1 ----
    var R: TRunRes:= Cx.Index(App, Db);
    var N: TRunRes:= Cx.Index(Nor, NDb);
    var Fields: string:= Cx.One(Db, 'SELECT COUNT(*) FROM concept_fields WHERE field_name <> ''''');
    var Tables: string:= Cx.One(Db, 'SELECT COUNT(*) FROM concept_fields WHERE field_name = ''''');
    FRec.Add('I1a index prints the copy line', Matches(R.Out, '^repository: copied 6 fields, \d+ texts from .*App\.dlrepo$'), Tail(R.Out, 4));  // dl:ok magic-literal@13ce -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    FRec.Add('I1b repo_copy.state = copied, hash and format recorded', Eq(Cx.One(Db, 'SELECT state FROM repo_copy'), 'copied') and (Num(Cx.One(Db, 'SELECT length(repo_sha256) FROM repo_copy')) = 64) and (Num(Cx.One(Db, 'SELECT copy_format FROM repo_copy')) >= 1));  // dl:ok magic-literal@637e -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    FRec.Add('I1c 6 field rows + 2 table rows', (Num(Fields) = 6) and (Num(Tables) = 2), 'fields=' + Fields + ' tables=' + Tables);  // dl:ok magic-literal@7e88 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    FRec.Add('I1d control: no repository = not configured, 0 rows, state recorded', Matches(N.Out, '^repository: not configured$') and (Num(Cx.One(NDb, 'SELECT COUNT(*) FROM concept_fields')) = 0) and Eq(Cx.One(NDb, 'SELECT state FROM repo_copy'), 'not-configured'), Tail(N.Out, 4));  // dl:ok magic-literal@9ac3 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    FRec.Add('I1e the concepts line counts texts and links', Matches(R.Out, '^concepts: \d+ project texts, \d+ links \(\d+ by name only\)$'), Tail(R.Out, 4));  // dl:ok magic-literal@baf5 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity

    // ---- I2 ----
    var Rt: TTable:= Cx.Sql(Db, 'SELECT text_kind, table_name, field_name, text FROM concept_texts WHERE place = ''repository'' ORDER BY table_name, field_name, text_kind, text');
    FRec.Add('I2a caption of CUSTOMERS.NAME', HasText(Rt, 'caption', 'CUSTOMERS', 'NAME', 'Customer name'));
    FRec.Add('I2b descriptions, white space collapsed', HasText(Rt, 'description', 'CUSTOMERS', 'NAME', 'Legal name of the buyer') and HasText(Rt, 'description', 'CUSTOMERS', 'NAME', 'Printed on every invoice'));
    FRec.Add('I2c table description on the table row', HasText(Rt, 'table-description', 'CUSTOMERS', '', 'Buyers of the shop'));
    var Ph: Integer:= 0;
    for var I: Integer:= 0 to High(Rt.Rows) do
      if TRegEx.IsMatch(Rt.Cell(I, 'text'), '^(summary|remarks) here$', [roIgnoreCase]) then Inc(Ph);
    FRec.Add('I2d placeholders are not copied (control: NOTES itself is a field row)', (Ph = 0) and (Num(Cx.One(Db, 'SELECT COUNT(*) FROM concept_fields WHERE table_name = ''CUSTOMERS'' AND field_name = ''NOTES''')) = 1), 'placeholder rows=' + IntToStr(Ph));

    // ---- I3 ----
    var Cf: TTable:= Cx.Sql(Db, 'SELECT table_name, field_name, caption, type_text, is_calculated, visible FROM concept_fields');
    var FldVal: TFunc<string, string, string, string>:=
      function(pT, pF, pCol: string): string
      begin
        Result:= NoVal;
        for var I2: Integer:= 0 to High(Cf.Rows) do
          if Eq(Cf.Cell(I2, 'table_name'), pT) and Eq(Cf.Cell(I2, 'field_name'), pF) then Exit(Cf.Cell(I2, pCol));
      end;
    FRec.Add('I3a visible / is_calculated / type_text', (Num(FldVal('CUSTOMERS', 'ID', 'visible')) = 0) and (Num(FldVal('CUSTOMERS', 'NAME', 'visible')) = 1) and (Num(FldVal('SUPPLIERS', 'NAME', 'is_calculated')) = 1) and
      (Num(FldVal('CUSTOMERS', 'NAME', 'is_calculated')) = 0) and Eq(FldVal('CUSTOMERS', 'NAME', 'type_text'), 'string(40)'));
    FRec.Add('I3b the table row has no caption; the field row has one', Eq(FldVal('CUSTOMERS', '', 'caption'), '') and SameStr(FldVal('CUSTOMERS', 'NAME', 'caption'), 'Customer name'));

    // ---- I4 / I5 ----
    var Pt: TTable:= Cx.Sql(Db, 'SELECT text_kind, table_name, field_name, text, uses FROM concept_texts WHERE place = ''project'' ORDER BY table_name, field_name, text_kind, text');
    var Ln: TTable:= Cx.Sql(Db, 'SELECT link_kind, confidence, table_name, field_name, form_name, form_class, component_name, dataset_name, symbol_id, via, caption, line FROM concept_links');
    var L: TFunc<string, string, string>:=
      function(pComp, pCol: string): string
      begin
        Result:= Ln.Cell(Ln.Find('component_name', pComp), pCol);
      end;
    FRec.Add('I4a a differing DisplayLabel is a project text', HasText(Pt, 'display-label', 'CUSTOMERS', 'NAME', 'Client name'));
    var Cl: TTable:= Cx.Sql(Db, 'SELECT place, text_kind FROM concept_texts WHERE text = ''Credit limit''');
    FRec.Add('I4b a DisplayLabel equal to the repository caption is stored once, as the caption', (Length(Cl.Rows) = 1) and Eq(Cl.Cell(0, 'place'), 'repository') and Eq(Cl.Cell(0, 'text_kind'), 'caption'));
    FRec.Add('I4c control: the link of that field still carries the label', SameStr(L('qryCustomersCREDIT_LIMIT', 'caption'), 'Credit limit'));
    var GcN: Integer:= 0;
    var GcRow: Integer:= -1;
    for var I: Integer:= 0 to High(Pt.Rows) do
      if Eq(Pt.Cell(I, 'text_kind'), 'grid-caption') and Eq(Pt.Cell(I, 'table_name'), 'CUSTOMERS') and Eq(Pt.Cell(I, 'field_name'), 'NAME') then
      begin
        Inc(GcN);
        GcRow:= I;
      end;
    FRec.Add('I5a `&` stripped and two columns with one caption collapse (uses = 2)', (GcN = 1) and SameStr(Pt.Cell(GcRow, 'text'), 'Cust. name') and (Num(Pt.Cell(GcRow, 'uses')) = 2));
    var Amp: string:= Cx.One(Db, 'SELECT COUNT(*) FROM concept_texts WHERE instr(text, char(38)) > 0');
    FRec.Add('I5b no stored text holds an accelerator (control: the fixture DFM has one)', (Num(Amp) = 0) and (Num(Cx.One(Db, 'SELECT COUNT(*) FROM concept_texts')) > 0) and TFile.ReadAllText(TPath.Combine(App, 'uMain.dfm')).Contains('Cust. &name'), 'rows with &: ' + Amp);
    FRec.Add('I5c TDBGrid Title.Caption is a grid caption', HasText(Pt, 'grid-caption', 'SUPPLIERS', 'NAME', 'Supplier (old grid)'));
    FRec.Add('I5d hints of a grid column (line break collapsed) and of an edit control', HasText(Pt, 'hint', 'CUSTOMERS', 'NAME', 'Name as printed on the invoice') and HasText(Pt, 'hint', 'CUSTOMERS', 'NAME', 'Type the legal name'));

    // ---- I6 ----
    FRec.Add('I6a persistent field of a one-table SELECT', Eq(L('qryCustomersNAME', 'link_kind'), 'persistent-field') and Eq(L('qryCustomersNAME', 'confidence'), 'resolved') and Eq(L('qryCustomersNAME', 'table_name'), 'CUSTOMERS') and  // dl:ok boolean-expression-complexity@105b -- REVIEWED 2026-12-09 DTEST4F: one runner check is one conjunction; the twin keeps it as one assertion for check-for-check parity
      Eq(L('qryCustomersNAME', 'field_name'), 'NAME') and Eq(L('qryCustomersNAME', 'via'), 'sql') and Eq(L('qryCustomersNAME', 'form_name'), 'frmMain') and Eq(L('qryCustomersNAME', 'form_class'), 'TfrmMain') and
      Eq(L('qryCustomersNAME', 'dataset_name'), 'qryCustomers') and (Num(L('qryCustomersNAME', 'symbol_id')) > 0) and (Num(L('qryCustomersNAME', 'line')) > 0) and SameStr(L('qryCustomersNAME', 'caption'), 'Client name'));
    FRec.Add('I6b TableName and Origin resolve', Eq(L('tblSuppliersNAME', 'via'), 'table-name') and Eq(L('tblSuppliersNAME', 'table_name'), 'SUPPLIERS') and Eq(L('qryJoinNAME', 'via'), 'origin') and
      Eq(L('qryJoinNAME', 'table_name'), 'SUPPLIERS') and Eq(L('qryJoinNAME', 'field_name'), 'NAME'));
    FRec.Add('I6c an aliased join column resolves to its table column', Eq(L('qryJoinCUSTOMER_ID', 'table_name'), 'CUSTOMERS') and Eq(L('qryJoinCUSTOMER_ID', 'field_name'), 'ID'));
    FRec.Add('I6d grid column through its data source', Eq(L('colName', 'link_kind'), 'grid-column') and Eq(L('colName', 'table_name'), 'CUSTOMERS') and Eq(L('colName', 'dataset_name'), 'qryCustomers') and SameStr(L('colName', 'caption'), 'Cust. name'));
    FRec.Add('I6e grid column the dataset cannot resolve: the repository binding wins (repo-grid)', Eq(L('colOther', 'via'), 'repo-grid') and Eq(L('colOther', 'table_name'), 'SUPPLIERS') and Eq(L('colOther', 'field_name'), 'NAME') and Eq(L('colOther', 'confidence'), 'resolved'));
    FRec.Add('I6f edit control and TDBGrid column', Eq(L('edtName', 'link_kind'), 'edit-control') and Eq(L('edtName', 'table_name'), 'CUSTOMERS') and Eq(L('edtName', 'field_name'), 'NAME') and Eq(L('grdOld.Columns[0]', 'table_name'), 'SUPPLIERS'));
    FRec.Add('I6g control: without the repository colOther is by name only', Eq(Cx.One(NDb, 'SELECT confidence FROM concept_links WHERE component_name = ''colOther'''), 'by-name-only') and Eq(Cx.One(NDb, 'SELECT table_name FROM concept_links WHERE component_name = ''colOther'''), ''));

    // ---- I7: one resolver, two callers ----
    var Rd: TRunRes:= Cx.Run(['repo', 'read-dfm', '--dfm', TPath.Combine(Nor, 'uMain.dfm'), '--direction', 'dfm-to-repo', '--repo', DlRepo]);
    var Seen: Integer:= 0;
    var Bad: string:= '';
    for var M: TMatch in TRegEx.Matches(Rd.Out, 'DL_GRID_COLUMNS frmMain\|tvCustomers\|(\w+):\s+-> TABLE_NAME=(\w*); FIELD_NAME=(\w+)', [roIgnoreCase]) do
    begin
      Inc(Seen);
      var Mine: TTable:= Cx.Sql(NDb, 'SELECT table_name, field_name FROM concept_links WHERE component_name = ''' + M.Groups[1].Value + '''');
      if (Length(Mine.Rows) <> 1) or not Eq(Mine.Cell(0, 'table_name'), M.Groups[2].Value) or ((M.Groups[2].Value <> '') and not Eq(Mine.Cell(0, 'field_name'), M.Groups[3].Value)) then Bad:= Bad + M.Value + ' ; ';
    end;
    FRec.Add('I7 every grid column has the table repo read-dfm reports (3+ columns compared)', (Seen >= 3) and (Bad = ''), 'seen=' + IntToStr(Seen) + ' bad=' + Bad + #10 + Rd.Out);  // dl:ok magic-literal@67ef -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity

    // ---- I8 ----
    var Hit: string:= Cx.One(Db, 'SELECT COUNT(*) FROM concept_texts_fts WHERE concept_texts_fts MATCH ''client''');
    var Miss: string:= Cx.One(Db, 'SELECT COUNT(*) FROM concept_texts_fts WHERE concept_texts_fts MATCH ''zzznowhere''');
    FRec.Add('I8 the FTS index answers (control: an absent word finds nothing)', (Num(Hit) >= 1) and (Num(Miss) = 0), 'hit=' + Hit + ' miss=' + Miss);

    // ---- I9 ----
    const StampQ = 'SELECT copied_at_unix, checked_at_unix, derived_at_unix FROM repo_copy';
    var Before: TTable:= Cx.Sql(Db, StampQ);
    Sleep(1200);  // dl:ok large-magic-number@67d8, magic-literal@67d8 -- REVIEWED 2026-12-09 DTEST4F: the runner own wait or limit, transcribed 1:1 for parity; REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    var R2: TRunRes:= Cx.Index(App, Db);
    var After: TTable:= Cx.Sql(Db, StampQ);
    FRec.Add('I9a second run: repository unchanged, concepts unchanged', Matches(R2.Out, '^repository: unchanged \(.*App\.dlrepo\)$') and Matches(R2.Out, '^concepts: unchanged$'), Tail(R2.Out, 4));  // dl:ok magic-literal@8d7d -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    FRec.Add('I9b copied_at and derived_at kept (control: checked_at moved)', (Num(After.Cell(0, 'copied_at_unix')) = Num(Before.Cell(0, 'copied_at_unix'))) and (Num(After.Cell(0, 'derived_at_unix')) = Num(Before.Cell(0, 'derived_at_unix'))) and
      (Num(After.Cell(0, 'checked_at_unix')) > Num(Before.Cell(0, 'checked_at_unix'))) and (Num(Before.Cell(0, 'copied_at_unix')) > 0));

    // ---- I10 ----
    Edit(Backup, 'DISPLAY_LABEL=Customer name', 'DISPLAY_LABEL=Buyer name');
    RR:= Cx.Run(['repo', 'restore', '--in', Backup, '--repo', DlRepo, '--replace']);
    var ParsedBefore: string:= Cx.One(Db, 'SELECT MAX(parsed_at) FROM files');
    Sleep(1200);  // dl:ok large-magic-number@67d8, magic-literal@67d8 -- REVIEWED 2026-12-09 DTEST4F: the runner own wait or limit, transcribed 1:1 for parity; REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    var R3: TRunRes:= Cx.Index(App, Db);
    var NewC: string:= Cx.One(Db, 'SELECT COUNT(*) FROM concept_texts WHERE text = ''Buyer name'' AND place = ''repository''');
    var OldC: string:= Cx.One(Db, 'SELECT COUNT(*) FROM concept_texts WHERE text = ''Customer name''');
    FRec.Add('I10a a changed repository is copied again; the old caption is gone', (RR.Code = 0) and Matches(R3.Out, '^repository: copied 6 fields') and (Num(NewC) = 1) and (Num(OldC) = 0), 'restore=' + IntToStr(RR.Code) + ' new=' + NewC + ' old=' + OldC + #10 + Tail(R3.Out, 4));  // dl:ok magic-literal@a1f0 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    FRec.Add('I10b control: no source file was parsed for it; the derived part followed', Eq(Cx.One(Db, 'SELECT MAX(parsed_at) FROM files'), ParsedBefore) and Matches(R3.Out, '^concepts: \d+ project texts'), Tail(R3.Out, 6));  // dl:ok magic-literal@a44c -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity

    // ---- I11 ----
    Edit(TPath.Combine(App, 'uMain.dfm'), 'DisplayLabel = ''Client name''', 'DisplayLabel = ''Patron name''');
    var R4: TRunRes:= Cx.Index(App, Db);
    NewC:= Cx.One(Db, 'SELECT COUNT(*) FROM concept_texts WHERE text = ''Patron name'' AND place = ''project''');
    OldC:= Cx.One(Db, 'SELECT COUNT(*) FROM concept_texts WHERE text = ''Client name''');
    FRec.Add('I11 an edited DisplayLabel: repository unchanged, new label stored, old one gone', Matches(R4.Out, '^repository: unchanged') and Matches(R4.Out, '^concepts: \d+ project texts') and (Num(NewC) = 1) and (Num(OldC) = 0), 'new=' + NewC + ' old=' + OldC + #10 + Tail(R4.Out, 4));  // dl:ok magic-literal@bfb9 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity

    // ---- I12: code links (call_literal_args; seeded when no emitter of this build filled it) ----
    if Num(Cx.One(Db, 'SELECT COUNT(*) FROM call_literal_args WHERE callee_name IN (''FieldByName'', ''FindField'')')) = 0 then SeedLiteralArgs(Cx, Db);
    Edit(TPath.Combine(App, 'uJoin.dfm'), 'Caption = ''Join''', 'Caption = ''Join 2''');
    var R5: TRunRes:= Cx.Index(App, Db);
    var Code: TTable:= Cx.Sql(Db, 'SELECT confidence, table_name, field_name, dataset_name, via, form_name, enclosing_symbol_id, line FROM concept_links WHERE link_kind = ''code'' ORDER BY file_id, line');
    var C1: Integer:= -1;
    var C2: Integer:= -1;
    var C3: Integer:= -1;
    var N1: Integer:= 0;
    var N2: Integer:= 0;
    var N3: Integer:= 0;
    var Loc: Integer:= 0;
    for var I: Integer:= 0 to High(Code.Rows) do
    begin
      if Eq(Code.Cell(I, 'dataset_name'), 'qryCustomers') then
      begin
        Inc(N1);
        C1:= I;
      end;
      if TRegEx.IsMatch(Code.Cell(I, 'dataset_name'), 'tblSuppliers$', [roIgnoreCase]) then
      begin
        Inc(N2);
        C2:= I;
      end;
      if Eq(Code.Cell(I, 'dataset_name'), 'pDs') and Eq(Code.Cell(I, 'field_name'), 'NAME') then
      begin
        Inc(N3);
        C3:= I;
      end;
      if Eq(Code.Cell(I, 'via'), 'Locate') then Inc(Loc);
    end;
    FRec.Add('I12a FieldByName on the unit''s own dataset is resolved to its table', (N1 = 1) and Eq(Code.Cell(C1, 'confidence'), 'resolved') and Eq(Code.Cell(C1, 'table_name'), 'CUSTOMERS') and Eq(Code.Cell(C1, 'field_name'), 'NAME') and  // dl:ok boolean-expression-complexity@7335 -- REVIEWED 2026-12-09 DTEST4F: one runner check is one conjunction; the twin keeps it as one assertion for check-for-check parity
      Eq(Code.Cell(C1, 'via'), 'FieldByName') and Eq(Code.Cell(C1, 'form_name'), 'frmMain') and (Num(Code.Cell(C1, 'enclosing_symbol_id')) > 0), Tail(R5.Out, 3));  // dl:ok magic-literal@ce33 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    FRec.Add('I12b FindField through a qualified receiver', (N2 = 1) and Eq(Code.Cell(C2, 'confidence'), 'resolved') and Eq(Code.Cell(C2, 'table_name'), 'SUPPLIERS') and Eq(Code.Cell(C2, 'via'), 'FindField'));
    FRec.Add('I12c control: a parameter receiver is by name only, with no table', (N3 = 1) and Eq(Code.Cell(C3, 'confidence'), 'by-name-only') and Eq(Code.Cell(C3, 'table_name'), ''));
    FRec.Add('I12d only the name accessors make a link (no Locate row)', (Loc = 0) and (Length(Code.Rows) >= 3));  // dl:ok magic-literal@746e -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity

    // ---- I13 ----
    var Links: string:= Cx.One(Db, 'SELECT COUNT(*) FROM concept_links');
    TFile.WriteAllText(Cfg, '{ }'#13#10, TEncoding.ASCII);
    var R6: TRunRes:= Cx.Index(App, Db);
    var RepoRows: Integer:= Num(Cx.One(Db, 'SELECT COUNT(*) FROM concept_texts WHERE place = ''repository''')) + Num(Cx.One(Db, 'SELECT COUNT(*) FROM concept_fields'));
    FRec.Add('I13a repository removed from the config: its rows are gone', Matches(R6.Out, '^repository: not configured$') and (RepoRows = 0) and Eq(Cx.One(Db, 'SELECT state FROM repo_copy'), 'not-configured') and Eq(Cx.One(Db, 'SELECT repo_sha256 FROM repo_copy'), ''), 'rows=' + IntToStr(RepoRows) + #10 + Tail(R6.Out, 4));  // dl:ok magic-literal@d7d0 -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    FRec.Add('I13b control: the links survive', (Num(Links) > 0) and (Num(Cx.One(Db, 'SELECT COUNT(*) FROM concept_links')) = Num(Links)), 'before=' + Links + ' after=' + Cx.One(Db, 'SELECT COUNT(*) FROM concept_links'));

    // ---- I14 ----
    TFile.WriteAllText(Cfg, CfgText, TEncoding.ASCII);
    var R7: TRunRes:= Cx.Index(App, Db);
    var Clean: Integer:= R7.Code;
    TFile.WriteAllText(DlRepo, 'this is not a repository'#13#10, TEncoding.ASCII);
    var R8: TRunRes:= Cx.Index(App, Db);
    FRec.Add('I14a unreadable: exit code of a clean run, the note, previous copy kept', (R8.Code = Clean) and Matches(R7.Out, '^repository: copied 6 fields') and Matches(R8.Out, '^repository: not readable: .*App\.dlrepo \(.+\); previous copy kept$') and
      (Num(Cx.One(Db, 'SELECT COUNT(*) FROM concept_fields WHERE field_name <> ''''')) = 6), 'code=' + IntToStr(R8.Code) + '/' + IntToStr(Clean) + #10 + Tail(R8.Out, 4));  // dl:ok magic-literal@c3df -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity
    FRec.Add('I14b state unreadable, last_error set', Eq(Cx.One(Db, 'SELECT state FROM repo_copy'), 'unreadable') and (Num(Cx.One(Db, 'SELECT length(last_error) FROM repo_copy')) > 0));

    // ---- I15 ----
    TFile.Delete(DlRepo);
    var R9: TRunRes:= Cx.Index(App, Db);
    FRec.Add('I15 missing: the note names the path, repository rows gone', Matches(R9.Out, '^repository: not found: .*App\.dlrepo$') and Eq(Cx.One(Db, 'SELECT state FROM repo_copy'), 'missing') and (Num(Cx.One(Db, 'SELECT COUNT(*) FROM concept_fields')) = 0), Tail(R9.Out, 4));  // dl:ok magic-literal@e8ec -- REVIEWED 2026-12-09 DTEST4F: the expected count, offset or literal of the runner own check, transcribed 1:1 for parity

    // ---- I16 ----
    var Nor2: string:= Fx.P('norepo2');
    TDirectory.Copy(Nor, Nor2);
    Fx.CopyFixture(FixRel, 'app2');
    var App2: string:= Fx.P('app2');
    Cx.Run(['repo', 'restore', '--in', TPath.Combine(App2, 'repo\App.txt'), '--repo', TPath.Combine(App2, 'repo\App.dlrepo')]);
    var Db2: string:= TT4fDb.Guard(Fx.P('app2.sqlite'));
    var NDb2: string:= TT4fDb.Guard(Fx.P('norepo2.sqlite'));
    var A2: TRunRes:= Cx.Index(App2, Db2);
    Cx.Index(Nor2, NDb2);
    const SumQ = 'SELECT (SELECT COUNT(*) FROM symbols) || ''/'' || (SELECT COUNT(*) FROM refs) || ''/'' || (SELECT COUNT(*) FROM call_edges)';
    var Ca: string:= Cx.One(Db2, SumQ);
    var Cn: string:= Cx.One(NDb2, SumQ);
    FRec.Add('I16 symbols / refs / call_edges are the same with and without a repository (control: I1 ran the step)', (Ca <> NoVal) and (Ca = Cn) and TRegEx.IsMatch(A2.Out, 'repository: copied', [roIgnoreCase]), 'with=' + Ca + ' without=' + Cn);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fS10V156ConiTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10V156ConiTest.T1ConiCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ConiCheck', ['I1a index prints the copy line', 'I1b repo_copy.state = copied, hash and format recorded', 'I1c 6 field rows + 2 table rows',
    'I1d control: no repository = not configured, 0 rows, state recorded', 'I1e the concepts line counts texts and links', 'I2a caption of CUSTOMERS.NAME',
    'I2b descriptions, white space collapsed', 'I2c table description on the table row', 'I2d placeholders are not copied (control: NOTES itself is a field row)',
    'I3a visible / is_calculated / type_text', 'I3b the table row has no caption; the field row has one', 'I4a a differing DisplayLabel is a project text',
    'I4b a DisplayLabel equal to the repository caption is stored once, as the caption', 'I4c control: the link of that field still carries the label',
    'I5a `&` stripped and two columns with one caption collapse (uses = 2)', 'I5b no stored text holds an accelerator (control: the fixture DFM has one)',
    'I5c TDBGrid Title.Caption is a grid caption', 'I5d hints of a grid column (line break collapsed) and of an edit control', 'I6a persistent field of a one-table SELECT',
    'I6b TableName and Origin resolve', 'I6c an aliased join column resolves to its table column', 'I6d grid column through its data source',
    'I6e grid column the dataset cannot resolve: the repository binding wins (repo-grid)', 'I6f edit control and TDBGrid column', 'I6g control: without the repository colOther is by name only',
    'I7 every grid column has the table repo read-dfm reports (3+ columns compared)', 'I8 the FTS index answers (control: an absent word finds nothing)',
    'I9a second run: repository unchanged, concepts unchanged', 'I9b copied_at and derived_at kept (control: checked_at moved)',
    'I10a a changed repository is copied again; the old caption is gone', 'I10b control: no source file was parsed for it; the derived part followed',
    'I11 an edited DisplayLabel: repository unchanged, new label stored, old one gone', 'I12a FieldByName on the unit''s own dataset is resolved to its table',
    'I12b FindField through a qualified receiver', 'I12c control: a parameter receiver is by name only, with no table', 'I12d only the name accessors make a link (no Locate row)',
    'I13a repository removed from the config: its rows are gone', 'I13b control: the links survive', 'I14a unreadable: exit code of a clean run, the note, previous copy kept',
    'I14b state unreadable, last_error set', 'I15 missing: the note names the path, repository rows gone',
    'I16 symbols / refs / call_edges are the same with and without a repository (control: I1 ran the step)']);
  TDUnitX.RegisterTestFixture(TDLT4fS10V156ConiTest);

end.
