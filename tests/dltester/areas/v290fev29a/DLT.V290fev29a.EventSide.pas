unit DLT.V290fev29a.EventSide;

/// <summary>2.9 lane FEV29-A: `repo event-side`, the event sides in `repo describe` and `repo info`, and the migration to
/// repository schema 13.</summary>
/// <remarks>Spec: docs\wiki\repo-event-side.md. The sample is an invented table DEMO_ORDER in a schema 12 file. Category
/// v290fev29a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>The engine on a schema 12 repository with stored events.</summary>
  [TestFixture]
  [Category('v290fev29a')]
  TDLV290Fev29aTest = class
  strict private
    FDir: string;
    FRepo: string;
    procedure Sql(const pSql: array of string);
    function Scalar(const pSql: string): string;
    function Engine(const pArgs: TArray<string>): TDLRunResult;
    procedure Ok(const pResult: TDLRunResult);
    procedure Migrate;
    procedure SetBody(const pBody: string);
    function SideOfBody(const pBody: string): string;
    function EventBytes: string;
  public
    /// <summary>A schema 12 repository: a data field with four events, a calculated field, an aggregate and a grid view.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>S1: every event is listed: validate, change and calculation = both, the others = client; the text of an aggregate is no
    /// event.</summary>
    [Test] procedure S1_List;
    /// <summary>S2: a validate body with ShowMessage stays on both sides and gets a warning with the name; not one marked client.</summary>
    [Test] procedure S2_UserInterfaceName;
    /// <summary>S3: a hand-set side survives --derive --apply; derived gives it back to the rule.</summary>
    [Test] procedure S3_HandSetSurvives;
    /// <summary>S4: --derive writes nothing without --apply, then corrects a stored side and drops an event with no code.</summary>
    [Test] procedure S4_Derive;
    /// <summary>S5: a stored derived side is not trusted: the rule and the code as it is now answer.</summary>
    [Test] procedure S5_NeverStale;
    /// <summary>S6: names that only look like user interface get no warning.</summary>
    [Test]
    [TestCase('string', 'raise Exception.Create(''ShowMessage'');', '|')]
    [TestCase('comment', '{ ShowMessage } // Application', '|')]
    [TestCase('member', 'FLog.ShowMessage(1);', '|')]
    [TestCase('macro', 'if {{Screen}} > 1 then Abort;', '|')]
    [TestCase('declared', 'var Screen: Integer; begin Screen := 1; end;', '|')]
    [TestCase('declared in a list', 'var A, Screen, B: Integer; begin Screen := 1; end;', '|')]
    [TestCase('inline', 'var Application := 1; Inc(Application);', '|')]
    [TestCase('own routine', 'procedure ShowMessage(A: Integer); begin end; begin ShowMessage(1); end;', '|')]
    [TestCase('longer name', 'ShowMessageCount := ShowMessageCount + 1;', '|')]
    [TestCase('memory table', 'if Sender is TdxMemData then Abort;', '|')]
    procedure S6_NotUserInterface(const pBody: string);
    /// <summary>S7: a user interface name in any of its forms gives the warning.</summary>
    [Test]
    [TestCase('unit', 'Vcl.Dialogs.ShowMessage(1);|ShowMessage', '|')]
    [TestCase('case', 'SHOWMESSAGE(1);|SHOWMESSAGE', '|')]
    [TestCase('object', 'Screen.Cursor := 1;|Screen', '|')]
    [TestCase('type', 'TForm(Sender.Owner).Caption := '''';|TForm', '|')]
    [TestCase('prefix', '(Sender as TcxTextEdit).Clear;|TcxTextEdit', '|')]
    [TestCase('member', 'edtQty.SetFocus;|SetFocus', '|')]
    [TestCase('branch', '{$IFDEF APP} MessageDlg(1); {$ENDIF}|MessageDlg', '|')]
    procedure S7_UserInterface(const pBody, pName: string);
    /// <summary>S8: a wrong --set is refused with exit 2 and nothing of the command is written.</summary>
    [Test]
    [TestCase('side', 'DEMO_ORDER.QTY.OnValidate=nobody')]
    [TestCase('form', 'QTY.OnValidate=both')]
    [TestCase('no side', 'DEMO_ORDER.QTY.OnValidate')]
    [TestCase('no code', 'DEMO_ORDER.QTY.OnSetText=both')]
    procedure S8_WrongSet(const pWrong: string);
    /// <summary>S9: a table with a dot in its name (a dataset home) can be set.</summary>
    [Test] procedure S9_DatasetHome;
    /// <summary>S10: a schema 12 file: --list works, --set and --derive --apply name the migration, no byte changes.</summary>
    [Test] procedure S10_OldSchema;
    /// <summary>S11: not one of the three modes, or two of them: exit 2.</summary>
    [Test] procedure S11_Usage;
    /// <summary>S12: dataset events of a layout run on both sides; the change event of an editor in the client.</summary>
    [Test] procedure S12_DatasetEvent;
    /// <summary>S13: no event is refused for the server, a visual one gets the warning.</summary>
    [Test] procedure S13_AnyEventOnServer;
    /// <summary>S14: a hand-set side is still there when the field row was dropped and written again.</summary>
    [Test] procedure S14_Regenerated;
    /// <summary>M1: the dry run counts the sides and writes nothing.</summary>
    [Test] procedure M1_DryRun;
    /// <summary>M2: --apply stores the sides and keeps every byte of event code.</summary>
    [Test] procedure M2_Apply;
    /// <summary>M3: a schema 2 file, whose Field events move into columns, gets sides too.</summary>
    [Test] procedure M3_FromSchema2;
    /// <summary>M4: a text backup brings a hand-set side back.</summary>
    [Test] procedure M4_Backup;
    /// <summary>D1: describe names the side, its source and the reason; the JSON document only with --event-sides.</summary>
    [Test] procedure D1_Describe;
    /// <summary>D2: info counts the sides as text and JSON.</summary>
    [Test] procedure D2_Info;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.WorkDir;

const
  OLD_SCHEMA = 12;
  VALIDATE = 'DEMO_ORDER.QTY.OnValidate';
  RULE_BOTH = 'both (derived: events that calculate or check run on both sides)';
  WARNING = '; warning: the code uses ';
  HOME = '@frmDemo.memOrder';
  { trailing blanks, a tab, quotes and both line ends: a migration has to keep them }
  ODD_BODY = 'if {{QTY}} < 0 then'#13#10#9'raise Exception.Create(''bad ''''qty'''''');  '#10' ';
  SQL_EVENT_BYTES = 'SELECT GROUP_CONCAT(C, ''|'') FROM (SELECT HEX(COALESCE("CALC_BODY", '''')) || HEX(COALESCE("ONGETTEXT_BODY", '''')) || ' +
    'HEX(COALESCE("ONSETTEXT_BODY", '''')) || HEX(COALESCE("ONVALIDATE_BODY", '''')) || HEX(COALESCE("ONCHANGE_BODY", '''')) || ' +
    'HEX(COALESCE("GRID_DISPLAYTEXT_BODY", '''')) || HEX(COALESCE("GRID_DRAWCELL_BODY", '''')) AS C FROM "DL_FIELDS_INFO" ' +
    'ORDER BY "TABLE_NAME", "FIELD_NAME") ';

procedure TDLV290Fev29aTest.Sql(const pSql: array of string);
var
  VConn: TFDConnection;
  VSql: string;
begin
  VConn := OpenRepository(FRepo, False);
  try
    for VSql in pSql do
      VConn.ExecSQL(VSql);
  finally
    VConn.Free;
  end;
end;

function TDLV290Fev29aTest.Scalar(const pSql: string): string;
var
  VConn: TFDConnection;
begin
  VConn := OpenRepository(FRepo, True);
  try
    Result := string(VConn.ExecSQLScalar(pSql));
  finally
    VConn.Free;
  end;
end;

function TDLV290Fev29aTest.Engine(const pArgs: TArray<string>): TDLRunResult;
begin
  Result := TDLEngine.Run(TArray<string>.Create('repo') + pArgs + TArray<string>.Create('--repo', FRepo), FDir);
end;

procedure TDLV290Fev29aTest.Ok(const pResult: TDLRunResult);
begin
  Assert.AreEqual<Integer>(0, pResult.ExitCode, pResult.Both);
end;

procedure TDLV290Fev29aTest.Migrate;
begin
  Ok(Engine(['migrate', '--apply']));
end;

procedure TDLV290Fev29aTest.SetBody(const pBody: string);
begin
  Sql(['UPDATE "DL_FIELDS_INFO" SET "ONVALIDATE_BODY" = ' + QuotedStr(pBody) + ' WHERE "TABLE_NAME" = ''DEMO_ORDER'' AND "FIELD_NAME" = ''QTY''']);
end;

function TDLV290Fev29aTest.SideOfBody(const pBody: string): string;
var
  VLine: string;
  VR: TDLRunResult;
begin
  SetBody(pBody);
  VR := Engine(['event-side', '--list', '--table', 'demo_order']);
  Ok(VR);
  for VLine in VR.StdOut.Split([#13, #10], TStringSplitOptions.ExcludeEmpty) do
    if VLine.StartsWith(VALIDATE + ' = ') then
      Exit(VLine.Substring(Length(VALIDATE + ' = ')));
  Result := VR.Both;
end;

function TDLV290Fev29aTest.EventBytes: string;
begin
  Result := Scalar(SQL_EVENT_BYTES) + '/' + Scalar('SELECT HEX("EVENT_CODE") FROM "DL_GRID_VIEW_EVENTS"');
end;

procedure TDLV290Fev29aTest.Setup;
begin
  FDir := TDLWorkDir.New('v290fev29a');
  FRepo := TPath.Combine(FDir, 'demo.dlrepo');
  CreateRepository(FRepo, OLD_SCHEMA);
  Sql(['INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "FIELD_TYPE", "ONVALIDATE_BODY", "ONGETTEXT_BODY", ' +
    '"ONCHANGE_BODY", "GRID_DRAWCELL_BODY") VALUES (''DEMO_ORDER'', ''QTY'', 1, 8, ' + QuotedStr(ODD_BODY) +
    ', ''Text := ''''x'''';'', ''Inc(FCount);'', ''ADone := True;'')',
    'INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "ISCALCULATED", "CALC_BODY") VALUES ' +
    '(''DEMO_ORDER'', ''TOTAL'', 2, 1, ''{{TOTAL}} := {{QTY}} * 2;'')',
    'INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "CALC_BODY") VALUES ' +
    '(''DEMO_ORDER'', ''SUM_QTY'', 5, ''SUM(QTY)'')',
    'INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "ONVALIDATE_BODY") VALUES ' +
    '(''' + HOME + ''', ''QTY'', 1, ''Abort;'')',
    'INSERT INTO "DL_GRID_VIEW_EVENTS" ("FORM_NAME", "VIEW_NAME", "EVENT_NAME", "TABLE_NAME", "EVENT_CODE") VALUES ' +
    '(''frmDemo'', ''gvOrder'', ''OnCustomDrawCell'', ''DEMO_ORDER'', ''ADone := False;'')']);
end;

procedure TDLV290Fev29aTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV290Fev29aTest.S1_List;
var
  VR: TDLRunResult;
  VRoot: TJSONValue;
begin
  Migrate;
  VR := Engine(['event-side', '--list']);
  Ok(VR);
  Assert.Contains(VR.StdOut, VALIDATE + ' = both (derived');
  Assert.Contains(VR.StdOut, 'DEMO_ORDER.TOTAL.OnCalcFields = both (derived');
  Assert.Contains(VR.StdOut, 'DEMO_ORDER.QTY.OnGetText = client (derived');
  Assert.Contains(VR.StdOut, 'DEMO_ORDER.QTY.OnChange = both (derived');
  Assert.Contains(VR.StdOut, 'DEMO_ORDER.QTY.OnCustomDrawCell = client (derived');
  Assert.Contains(VR.StdOut, 'frmDemo.gvOrder.OnCustomDrawCell [View] = client (derived');
  Assert.IsFalse(VR.StdOut.Contains('SUM_QTY'), 'an aggregate has an expression, no event');
  Assert.Contains(VR.StdOut, '7 events: 3 client, 0 server, 4 both (0 set by hand)');
  VR := Engine(['event-side', '--list', '--table', 'DEMO_ORDER', '--json']);
  Ok(VR);
  VRoot := TJSONObject.ParseJSONValue(VR.StdOut);
  try
    Assert.IsNotNull(VRoot, VR.StdOut);
    Assert.AreEqual<Integer>(5, (VRoot.FindValue('events') as TJSONArray).Count);
    Assert.AreEqual('DEMO_ORDER', VRoot.GetValue<string>('events[0].table'));
    Assert.AreEqual('both', VRoot.GetValue<string>('events[4].side'));
    Assert.AreEqual<Integer>(2, VRoot.GetValue<Integer>('counts.client'));
    Assert.AreEqual<Integer>(0, VRoot.GetValue<Integer>('counts.warnings'));
  finally
    VRoot.Free;
  end;
end;

procedure TDLV290Fev29aTest.S2_UserInterfaceName;
begin
  Migrate;
  Assert.AreEqual(RULE_BOTH + WARNING + 'ShowMessage', SideOfBody('if {{QTY}} < 0 then ShowMessage(''bad'');'));
  Assert.Contains(Engine(['event-side', '--list']).StdOut, '4 both (0 set by hand); 1 with a warning');
  Ok(Engine(['event-side', '--set', VALIDATE + '=client']));
  Assert.AreEqual('client (set)', SideOfBody('if {{QTY}} < 0 then ShowMessage(''bad'');'));
end;

procedure TDLV290Fev29aTest.S3_HandSetSurvives;
var
  VR: TDLRunResult;
begin
  Migrate;
  VR := Engine(['event-side', '--set', LowerCase(VALIDATE) + '=server', '--set', 'DEMO_ORDER.TOTAL.OnCalcFields=client']);
  Ok(VR);
  Assert.Contains(VR.StdOut, VALIDATE + ' = server (set)');
  SetBody('ShowMessage(''bad'');');
  VR := Engine(['event-side', '--derive', '--apply']);
  Ok(VR);
  Assert.Contains(VR.StdOut, '0 changes written; 2 set by hand kept');
  Assert.AreEqual('server|set', Scalar('SELECT "SIDE" || ''|'' || "SIDE_SOURCE" FROM "DL_EVENT_SIDES" WHERE "OWNER_NAME" = ''DEMO_ORDER'' AND ' +
    '"ITEM_NAME" = ''QTY'' AND "EVENT_NAME" = ''OnValidate'''));
  Ok(Engine(['event-side', '--set', VALIDATE + '=derived']));
  Assert.AreEqual('both|derived|events that calculate or check run on both sides', Scalar('SELECT "SIDE" || ''|'' || "SIDE_SOURCE" || ''|'' || "REASON" FROM ' +
    '"DL_EVENT_SIDES" WHERE "OWNER_NAME" = ''DEMO_ORDER'' AND "ITEM_NAME" = ''QTY'' AND "EVENT_NAME" = ''OnValidate'''));
end;

procedure TDLV290Fev29aTest.S4_Derive;
const
  COUNT_SQL = 'SELECT GROUP_CONCAT("SIDE", '','') FROM (SELECT "SIDE" FROM "DL_EVENT_SIDES" WHERE "OWNER_NAME" = ''DEMO_ORDER'' ' +
    'ORDER BY "ITEM_NAME", "EVENT_NAME")';
var
  VR: TDLRunResult;
begin
  Migrate;
  Assert.AreEqual('both,client,client,both,both', Scalar(COUNT_SQL));
  Sql(['UPDATE "DL_EVENT_SIDES" SET "SIDE" = ''client'' WHERE "OWNER_NAME" = ''DEMO_ORDER'' AND "EVENT_NAME" = ''OnValidate''',
    'UPDATE "DL_FIELDS_INFO" SET "ONCHANGE_BODY" = NULL']);
  VR := Engine(['event-side', '--derive']);
  Ok(VR);
  Assert.Contains(VR.StdOut, '~ ' + VALIDATE + ' = ' + RULE_BOTH + ', was client');
  Assert.Contains(VR.StdOut, '- DEMO_ORDER.QTY.OnChange');
  Assert.Contains(VR.StdOut, '2 changes (dry run');
  Assert.AreEqual('both,client,client,client,both', Scalar(COUNT_SQL), 'a dry run writes nothing');
  Ok(Engine(['event-side', '--derive', '--apply']));
  Assert.AreEqual('client,client,both,both', Scalar(COUNT_SQL));
  Assert.Contains(Engine(['event-side', '--derive']).StdOut, '0 changes (dry run');
end;

procedure TDLV290Fev29aTest.S5_NeverStale;
begin
  Migrate;
  Sql(['UPDATE "DL_EVENT_SIDES" SET "SIDE" = ''client'' WHERE "EVENT_NAME" = ''OnValidate''']);
  Assert.AreEqual(RULE_BOTH, SideOfBody('Abort;'));
  Assert.AreEqual(RULE_BOTH + WARNING + 'Application', SideOfBody('Application.Terminate;'));
end;

procedure TDLV290Fev29aTest.S6_NotUserInterface(const pBody: string);
begin
  Assert.AreEqual(RULE_BOTH, SideOfBody(pBody));
end;

procedure TDLV290Fev29aTest.S7_UserInterface(const pBody, pName: string);
begin
  Assert.AreEqual(RULE_BOTH + WARNING + pName, SideOfBody(pBody));
end;

procedure TDLV290Fev29aTest.S8_WrongSet(const pWrong: string);
var
  VR: TDLRunResult;
begin
  Migrate;
  VR := Engine(['event-side', '--set', 'DEMO_ORDER.TOTAL.OnCalcFields=server', '--set', pWrong]);
  Assert.AreEqual<Integer>(2, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdErr, 'repo event-side: ');
  Assert.AreEqual('0', Scalar('SELECT COUNT(*) FROM "DL_EVENT_SIDES" WHERE "SIDE_SOURCE" = ''set'''), 'all or none');
end;

procedure TDLV290Fev29aTest.S9_DatasetHome;
begin
  Migrate;
  Ok(Engine(['event-side', '--set', HOME + '.QTY.OnValidate=client']));
  Assert.AreEqual(HOME, Scalar('SELECT "OWNER_NAME" FROM "DL_EVENT_SIDES" WHERE "SIDE_SOURCE" = ''set'''));
end;

procedure TDLV290Fev29aTest.S10_OldSchema;
var
  VBefore: TBytes;
  VR: TDLRunResult;
begin
  VBefore := TFile.ReadAllBytes(FRepo);
  VR := Engine(['event-side', '--list']);
  Ok(VR);
  Assert.Contains(VR.StdOut, VALIDATE + ' = both (derived');
  VR := Engine(['event-side', '--set', VALIDATE + '=server']);
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdErr, 'repo migrate --apply');
  VR := Engine(['event-side', '--derive', '--apply']);
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
  Assert.AreEqual(TEncoding.ANSI.GetString(VBefore), TEncoding.ANSI.GetString(TFile.ReadAllBytes(FRepo)));
end;

procedure TDLV290Fev29aTest.S11_Usage;
begin
  Assert.AreEqual<Integer>(2, Engine(['event-side']).ExitCode);
  Assert.AreEqual<Integer>(2, Engine(['event-side', '--list', '--derive']).ExitCode);
end;

procedure TDLV290Fev29aTest.S12_DatasetEvent;
var
  VR: TDLRunResult;
begin
  Sql(['INSERT INTO "DL_LAYOUT_EVENTS" ("TABLE_NAME", "FIELD_NAME", "LAYOUT_TYPE", "EVENT_NAME", "EVENT_CODE") VALUES ' +
    '(''DEMO_ORDER'', ''QTY'', ''TFDQuery'', ''BeforePost'', ''Abort;'')',
    'INSERT INTO "DL_LAYOUT_EVENTS" ("TABLE_NAME", "FIELD_NAME", "LAYOUT_TYPE", "EVENT_NAME", "EVENT_CODE") VALUES ' +
    '(''DEMO_ORDER'', ''QTY'', ''TcxTextEdit'', ''OnChange'', ''Abort;'')']);
  VR := Engine(['event-side', '--list']);
  Ok(VR);
  Assert.Contains(VR.StdOut, 'DEMO_ORDER.QTY.BeforePost [TFDQuery] = both (derived: dataset events run on both sides)');
  Assert.Contains(VR.StdOut, 'DEMO_ORDER.QTY.OnChange [TcxTextEdit] = client (derived');
end;

procedure TDLV290Fev29aTest.S13_AnyEventOnServer;
var
  VR: TDLRunResult;
begin
  Migrate;
  Sql(['UPDATE "DL_GRID_VIEW_EVENTS" SET "EVENT_CODE" = ''Screen.Cursor := 1;''']);
  VR := Engine(['event-side', '--set', 'DEMO_ORDER.QTY.OnGetText=server', '--set', 'frmDemo.gvOrder.OnCustomDrawCell=both']);
  Ok(VR);
  Assert.Contains(VR.StdOut, 'DEMO_ORDER.QTY.OnGetText = server (set)'#13#10);
  Assert.Contains(VR.StdOut, 'frmDemo.gvOrder.OnCustomDrawCell [View] = both (set)' + WARNING + 'Screen');
end;

procedure TDLV290Fev29aTest.S14_Regenerated;
begin
  Migrate;
  Ok(Engine(['event-side', '--set', VALIDATE + '=server']));
  Sql(['DELETE FROM "DL_FIELDS_INFO" WHERE "TABLE_NAME" = ''DEMO_ORDER'' AND "FIELD_NAME" = ''QTY''']);
  Ok(Engine(['event-side', '--derive', '--apply']));
  Sql(['INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND") VALUES (''DEMO_ORDER'', ''QTY'', 1)']);
  Assert.AreEqual('server (set)', SideOfBody('Abort;'));
end;

procedure TDLV290Fev29aTest.M1_DryRun;
var
  VBefore: TBytes;
  VR: TDLRunResult;
begin
  VBefore := TFile.ReadAllBytes(FRepo);
  VR := Engine(['migrate']);
  Ok(VR);
  Assert.Contains(VR.StdOut, 'v12 -> v15: add DL_FIELDS_INFO.LONG_LABEL, SENSITIVE, create DL_EVENT_SIDES, DL_DATASET_EVENTS, ');
  Assert.Contains(VR.StdOut, 'derive the side of 7 events');
  Assert.AreEqual(TEncoding.ANSI.GetString(VBefore), TEncoding.ANSI.GetString(TFile.ReadAllBytes(FRepo)));
end;

procedure TDLV290Fev29aTest.M2_Apply;
var
  VBefore: string;
begin
  VBefore := EventBytes;
  Assert.IsTrue(VBefore.Contains('0D0A09'), 'the control: the sample has the odd bytes');
  Migrate;
  Assert.AreEqual(VBefore, EventBytes);
  Assert.AreEqual('15', Scalar('PRAGMA user_version'));
  Assert.AreEqual('7', Scalar('SELECT COUNT(*) FROM "DL_EVENT_SIDES" WHERE "SIDE_SOURCE" = ''derived'''));
  Assert.AreEqual<Integer>(1, Length(TDirectory.GetFiles(FDir, '*.before-migrate-*.txt')), 'the backup');
end;

procedure TDLV290Fev29aTest.M3_FromSchema2;
var
  VR: TDLRunResult;
begin
  FRepo := TPath.Combine(FDir, 'two.dlrepo');
  CreateRepository(FRepo, 2);
  Sql(['INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME") VALUES (''DEMO_ORDER'', ''QTY'')',
    'INSERT INTO "DL_LAYOUT_EVENTS" ("TABLE_NAME", "FIELD_NAME", "LAYOUT_TYPE", "EVENT_NAME", "EVENT_CODE") VALUES ' +
    '(''DEMO_ORDER'', ''QTY'', ''Field'', ''OnValidate'', ''Abort;'')',
    'INSERT INTO "DL_LAYOUT_EVENTS" ("TABLE_NAME", "FIELD_NAME", "LAYOUT_TYPE", "EVENT_NAME", "EVENT_CODE") VALUES ' +
    '(''DEMO_ORDER'', ''QTY'', ''TcxGridDBTableView'', ''OnValidate'', ''Abort;'')']);
  VR := Engine(['migrate', '--apply']);
  Ok(VR);
  Assert.Contains(VR.StdOut, 'derive the side of 2 events');
  Assert.AreEqual('both,client', Scalar('SELECT GROUP_CONCAT("SIDE", '','') FROM (SELECT "SIDE" FROM "DL_EVENT_SIDES" ORDER BY "SCOPE")'));
end;

procedure TDLV290Fev29aTest.M4_Backup;
var
  VText: string;
begin
  Migrate;
  Ok(Engine(['event-side', '--set', VALIDATE + '=server']));
  VText := TPath.Combine(FDir, 'b.txt');
  Ok(Engine(['backup', '--output', VText]));
  FRepo := TPath.Combine(FDir, 'restored.dlrepo');
  CreateRepository(FRepo);
  Ok(Engine(['restore', '--in', VText, '--replace']));
  Assert.AreEqual('server', Scalar('SELECT "SIDE" FROM "DL_EVENT_SIDES" WHERE "SIDE_SOURCE" = ''set'''));
end;

procedure TDLV290Fev29aTest.D1_Describe;
var
  VR: TDLRunResult;
  VRoot: TJSONValue;
begin
  Migrate;
  Ok(Engine(['event-side', '--set', 'DEMO_ORDER.TOTAL.OnCalcFields=server']));
  VR := Engine(['describe', '--table', 'DEMO_ORDER']);
  Ok(VR);
  Assert.Contains(VR.StdOut, 'EVENT QTY.OnValidate side=both source=derived reason="');
  Assert.Contains(VR.StdOut, 'EVENT TOTAL.OnCalcFields side=server source=set');
  Assert.IsFalse(VR.StdOut.Contains(' warning='), VR.StdOut);
  SetBody('ShowMessage(1);');
  Assert.Contains(Engine(['describe', '--table', 'DEMO_ORDER']).StdOut, ' warning="the code uses ShowMessage"');
  VR := Engine(['describe', '--table', 'DEMO_ORDER', '--json']);
  Ok(VR);
  Assert.IsFalse(VR.StdOut.Contains('event_sides'), 'the frozen document');
  VR := Engine(['describe', '--table', 'DEMO_ORDER', '--json', '--event-sides']);
  Ok(VR);
  VRoot := TJSONObject.ParseJSONValue(VR.StdOut);
  try
    Assert.IsNotNull(VRoot, VR.StdOut);
    Assert.AreEqual<Integer>(5, (VRoot.FindValue('event_sides') as TJSONArray).Count);
  finally
    VRoot.Free;
  end;
end;

procedure TDLV290Fev29aTest.D2_Info;
var
  VR: TDLRunResult;
  VRoot: TJSONValue;
begin
  Migrate;
  Ok(Engine(['event-side', '--set', VALIDATE + '=server']));
  VR := Engine(['info']);
  Ok(VR);
  Assert.Contains(VR.StdOut, 'event sides: 7 events: 3 client, 1 server, 3 both (1 set by hand)');
  VR := Engine(['info', '--json']);
  Ok(VR);
  VRoot := TJSONObject.ParseJSONValue(VR.StdOut);
  try
    Assert.IsNotNull(VRoot, VR.StdOut);
    Assert.AreEqual<Integer>(1, VRoot.GetValue<Integer>('eventSides.set'));
    Assert.AreEqual<Integer>(3, VRoot.GetValue<Integer>('eventSides.both'));
  finally
    VRoot.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290Fev29aTest);

end.