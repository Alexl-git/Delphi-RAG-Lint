unit DLT.V290fev29b.FieldEvents;

/// <summary>2.9 lane FEV29-B: `--field-events on|off` of repo gen-orm, gen-dataservice and update-orm.</summary>
/// <remarks>Spec: docs\wiki\field-repository.md, "Stored field events in the units". The tables of fixture\demo.sql are invented, their events are in
/// fixture\events.sql; PARCEL, with every column type, is the sample of v270ormbin27. Category v290fev29b.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>A step of the setup that failed.</summary>
  EFev29bSetup = class(Exception);

  /// <summary>The generated units with the stored events of the demo tables.</summary>
  [TestFixture]
  [Category('v290fev29b')]
  TDLV290Fev29bTest = class
  strict private
    FFx: TC4Fx;
    function Repo(const pArgs: TArray<string>): TDLProcResult;
    procedure Ok(const pArgs: TArray<string>);
    procedure Sql(const pSql: string);
    procedure Generate(const pDir: string; const pEvents: TArray<string>);
    function Update(const pExtra: TArray<string>): TDLProcResult;
    function Orm(const pFile: string; const pDir: string = 'orm'): string;
    procedure PutOrm(const pFile, pText: string);
    procedure Replace(const pFile, pOld, pNew: string);
    function Snapshot(const pDir: string): string;
    procedure IndexShared(const pUnitText: string);
  public
    /// <summary>A repository of the demo tables with their events, and the units generated with --field-events on.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>P1: the generated units run on Firebird: Save refuses a bad row and logs the stored message, a direct call raises it; a
    /// calculated field has one value on client and server; two threads check rows at once; every column type goes into the row
    /// of an event and back.</summary>
    [Test] procedure P1_ProgramRuns;
    /// <summary>P2: the same program compiles for Win32.</summary>
    [Test] procedure P2_CompilesForWin32;
    /// <summary>P3: units of the older form, with both stream forms and enumeration columns, compile and run an event.</summary>
    [Test] procedure P3_OlderFormAndEnumerations;
    /// <summary>G1: `off` and no option give the same units, without a line of event code; control: `on` has it.</summary>
    [Test] procedure G1_OffIsTheOldOutput;
    /// <summary>G2: only `on` lines are added: every numbered region, so the stream too, is the same with and without events.</summary>
    [Test] procedure G2_StreamUnchanged;
    /// <summary>G3: the server unit has the events marked server or both and no client event; it states the thread rule.</summary>
    [Test] procedure G3_SidesDecide;
    /// <summary>G4: code with a user interface name is generated, with a comment and a warning that name it.</summary>
    [Test] procedure G4_UserInterfaceWarning;
    /// <summary>G5: code that reads a field of another table is not generated and is named; the exit code is 1.</summary>
    [Test] procedure G5_OtherTableRefused;
    /// <summary>G6: a table without stored events has no line of event code.</summary>
    [Test] procedure G6_PlainTable;
    /// <summary>G7: a grid event gets the row in front of its own parameters.</summary>
    [Test] procedure G7_GridEvent;
    /// <summary>G8: a calculation that reads a field the server does not have is refused, and what reads it too; the rest stays.</summary>
    [Test] procedure G8_ChainOfRefusals;
    /// <summary>G9: a cycle of calculated fields is named and none of them is generated.</summary>
    [Test] procedure G9_Cycle;
    /// <summary>G10: a grid view event marked server is named, as no table unit has a place for it.</summary>
    [Test] procedure G10_ViewEvent;
    /// <summary>G11: an event of the dataset itself (DL_DATASET_EVENTS) becomes a method of the server unit; one of a dataset without a
    /// table is named with the reason, and one marked client stays out.</summary>
    [Test] procedure G11_DatasetEvent;
    /// <summary>U1: update-orm changes nothing right after gen-orm and gen-dataservice, and a second run neither.</summary>
    [Test] procedure U1_NothingToDo;
    /// <summary>U2: changed stored code is renewed; an event marked client goes, also from the declarations.</summary>
    [Test] procedure U2_Renewed;
    /// <summary>U3: a method changed by hand is kept, named and still declared; --overwrite-edited replaces it.</summary>
    [Test] procedure U3_HandEditKept;
    /// <summary>U4: hand code outside the regions stays, byte for byte.</summary>
    [Test] procedure U4_HandCodeKept;
    /// <summary>U5: without the option update-orm keeps the event code as it is.</summary>
    [Test] procedure U5_NoOptionKeeps;
    /// <summary>U6: `off` takes the event code out of the units again; not when a method was changed by hand.</summary>
    [Test] procedure U6_OffRemoves;
    /// <summary>U7: event code can be added to units generated without it.</summary>
    [Test] procedure U7_AddedLater;
    /// <summary>U8: a shared region changed by hand: the unit is left alone when it would have to change.</summary>
    [Test] procedure U8_SharedRegionEdited;
    /// <summary>N1: a verb that writes whole units keeps a method changed by hand.</summary>
    [Test] procedure N1_FreshUnitKeepsHandEdit;
    /// <summary>N3: it says how many lines of the unit on disk it does not write; none for a unit it wrote itself.</summary>
    [Test] procedure N3_LostLines;
    /// <summary>N2: such a verb without the option does not write over event code.</summary>
    [Test] procedure N2_FreshUnitNeedsAnAnswer;
    /// <summary>V1: a variable of a unit in stored code: one warning with unit and line; no warning for a local of that name, a thread
    /// variable, a constant or a variable no other unit sees.</summary>
    [Test]
    [TestCase('variable', 'Inc(GCount);|1', '|')]
    [TestCase('twice', 'Inc(GCount); Inc(GCount);|1', '|')]
    [TestCase('with its unit', 'Inc(uShared.GCount);|1', '|')]
    [TestCase('local', 'var GCount := 1; Inc(GCount);|0', '|')]
    [TestCase('member', 'if Sender.GCount > 1 then Abort;|0', '|')]
    [TestCase('string', 'raise Exception.Create(''GCount'');|0', '|')]
    [TestCase('thread variable', 'Inc(GOfThread);|0', '|')]
    [TestCase('constant', 'if CLimit > 1 then Abort;|0', '|')]
    [TestCase('writeable constant', 'Inc(CState);|1', '|')]
    [TestCase('hidden', 'Inc(GHidden);|0', '|')]
    procedure V1_UnitVariable(const pBody: string; pCount: Integer);
    /// <summary>V2: without an index the run says that the check did not run.</summary>
    [Test] procedure V2_NoIndex;
    /// <summary>V3: IsNull of a number is named: a row object has no NULL for it; of a text it is not.</summary>
    [Test] procedure V3_IsNull;
    /// <summary>R1: read-orm finds no change in units with event methods, in both forms of the units; control: a property written by hand
    /// into such a class is found.</summary>
    [Test] procedure R1_ReadBackFindsNothing;
    /// <summary>E1: another value, and a verb without the option, are refused.</summary>
    [Test] procedure E1_Usage;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.V270ormbin27.Common;

const
  FIXTURE = 'tests\dltester\areas\v290fev29b\fixture\';
  SAMPLE_FIXTURE = 'tests\dltester\areas\v270ormbin27\fixture\';
  SCHEMA = 'schema.sql';
  REPO_FILE = 'demo.dlrepo';
  INDEX_FILE = 'demo.sqlite';
  ORM_DIR = 'orm';
  EVENTS = '--field-events';
  ORDER_UNIT = 'uDEMO_ORDER.PAS';
  ORDER_INTERFACE = 'iDEMO_ORDER.PAS';
  ORDER_SERVER = 'uDEMO_ORDER_SERVER.PAS';
  EVENT_MARK = 'DLFR DEMO_ORDER.';
  QTY_REGION = 'DEMO_ORDER.Event.QTY.Field.OnValidate';
  QTY_CODE = 'Quantity must be at least 1';
  HAND_CODE = 'Quantity must be a number above 0';
  WARNED = 'warning ';
  NOTHING_CHANGED = '0 new, 0 changed';
  MSG_LEN = 1500;

function TDLV290Fev29bTest.Repo(const pArgs: TArray<string>): TDLProcResult;
begin
  var Args: TArray<string>:= ['repo'];
  Args:= Args + pArgs + ['--repo', FFx.P(REPO_FILE)];
  Result:= TT3.Go(FFx, Args);
end;

procedure TDLV290Fev29bTest.Ok(const pArgs: TArray<string>);
begin
  var R: TDLProcResult:= Repo(pArgs);
  if R.ExitCode <> 0 then
    raise EFev29bSetup.CreateFmt('%s: exit %d: %s', [pArgs[0], R.ExitCode, Copy(R.Both, 1, MSG_LEN)]);
end;

procedure TDLV290Fev29bTest.Sql(const pSql: string);
var
  Conn: TFDConnection;
begin
  Conn:= OpenRepository(FFx.P(REPO_FILE), False);
  try
    Conn.ResourceOptions.MacroCreate:= False;
    Conn.ResourceOptions.MacroExpand:= False;
    Conn.ResourceOptions.ParamCreate:= False;
    Conn.ResourceOptions.EscapeExpand:= False;
    for var Line: string in pSql.Split([#10]) do
      if Line.Trim <> '' then
        Conn.ExecSQL(Line.Trim);
  finally
    Conn.Free;
  end;
end;

procedure TDLV290Fev29bTest.Generate(const pDir: string; const pEvents: TArray<string>);
begin
  TDirectory.CreateDirectory(FFx.P(pDir));
  { exit code 1: BIG.OnValidate is refused }
  Repo(TArray<string>.Create('gen-orm', '--code-dir', FFx.P(pDir), '--base-units', 'on', '--apply', '--no-manifest', '--no-backup') + pEvents);
  Repo(TArray<string>.Create('gen-dataservice', '--code-dir', FFx.P(pDir), '--server-dir', FFx.P(pDir), '--base-units', 'on', '--apply',
    '--no-manifest', '--no-backup') + pEvents);
end;

function TDLV290Fev29bTest.Update(const pExtra: TArray<string>): TDLProcResult;
begin
  Result:= Repo(TArray<string>.Create('update-orm', '--code-dir', FFx.P(ORM_DIR), '--server-dir', FFx.P(ORM_DIR), '--base-units', 'on', '--apply',
    '--save-form', 'current', '--no-manifest', '--no-backup') + pExtra);
end;

function TDLV290Fev29bTest.Orm(const pFile, pDir: string): string;
begin
  Result:= TFile.ReadAllText(FFx.P(pDir + '\' + pFile));
end;

procedure TDLV290Fev29bTest.PutOrm(const pFile, pText: string);
begin
  TFile.WriteAllText(FFx.P(ORM_DIR + '\' + pFile), pText, TEncoding.ASCII);
end;

procedure TDLV290Fev29bTest.Replace(const pFile, pOld, pNew: string);
begin
  var Text: string:= Orm(pFile);
  Assert.Contains(Text, pOld);
  PutOrm(pFile, Text.Replace(pOld, pNew));
end;

{ every unit of a folder; the GUID of an interface is new in each run }
function TDLV290Fev29bTest.Snapshot(const pDir: string): string;
begin
  var Units: TArray<string>:= nil;
  for var FileName: string in TDirectory.GetFiles(FFx.P(pDir), '*.PAS') do
    Units:= Units + ['=== ' + TPath.GetFileName(FileName), TFile.ReadAllText(FileName)];
  Result:= TRegEx.Replace(string.Join(sLineBreak, Units), '\[''\{[0-9A-F-]+\}''\]', '[GUID]');
end;

procedure TDLV290Fev29bTest.Setup;
begin
  FFx:= TC4Fx.Create('v290fev29b');
  FFx.Put(SCHEMA, TFile.ReadAllText(TDLPaths.Repo(FIXTURE + 'demo.sql')) + TFile.ReadAllText(TDLPaths.Repo(SAMPLE_FIXTURE + 'sample.sql')));
  Ok(['init']);
  Ok(['seed-fb', '--ddl', FFx.P(SCHEMA), '--apply']);
  Sql(TFile.ReadAllText(TDLPaths.Repo(FIXTURE + 'events.sql')));
  Ok(['event-side', '--set', 'DEMO_ORDER.TITLE.OnGetText=server', '--set', 'DEMO_ORDER.HINT.OnCalcFields=client']);
  Generate(ORM_DIR, [EVENTS, 'on']);
end;

procedure TDLV290Fev29bTest.TearDown;
begin
  FreeAndNil(FFx);
end;

procedure TDLV290Fev29bTest.P1_ProgramRuns;
begin
  FFx.Put('Events.dpr', TFile.ReadAllText(TDLPaths.Repo(FIXTURE + 'Events.dpr.txt')));
  FFx.Put('SampleRows.pas', TFile.ReadAllText(TDLPaths.Repo(SAMPLE_FIXTURE + 'SampleRows.pas.txt')));
  Assert.AreEqual('', Copy(CompileProgram(FFx, WIN64_BITS, 'Events', FFx.P(ORM_DIR), 'out64'), 1, MSG_LEN));
  var Output: string:= StartOnFirebird(FFx, 'out64', 'Events', SCHEMA);
  for var Step: string in ['bad row refused', 'good row saved and loaded', 'stored message', 'calculated on both sides', 'display text',
    'changed column taken back', 'dataset event', 'two threads', 'all types', 'empty', 'longest', 'foreign', 'stream'] do
    Assert.Contains(Output, Step + ': ok');
  Assert.Contains(Output, 'ALL OK');
end;

procedure TDLV290Fev29bTest.P2_CompilesForWin32;
begin
  FFx.Put('Events.dpr', TFile.ReadAllText(TDLPaths.Repo(FIXTURE + 'Events.dpr.txt')));
  FFx.Put('SampleRows.pas', TFile.ReadAllText(TDLPaths.Repo(SAMPLE_FIXTURE + 'SampleRows.pas.txt')));
  Assert.AreEqual('', Copy(CompileProgram(FFx, WIN32_BITS, 'Events', FFx.P(ORM_DIR), 'out32'), 1, MSG_LEN));
end;

procedure TDLV290Fev29bTest.P3_OlderFormAndEnumerations;
begin
  TDirectory.CreateDirectory(FFx.P('older'));
  Repo(['gen-orm', '--code-dir', FFx.P('older'), '--table', 'DEMO_KIND', '--apply', EVENTS, 'on']);
  Repo(['gen-dataservice', '--code-dir', FFx.P('older'), '--server-dir', FFx.P('older'), '--client-dir', FFx.P('older'), '--table', 'DEMO_KIND', '--apply', EVENTS, 'on']);
  FFx.Put('Kinds.dpr', TFile.ReadAllText(TDLPaths.Repo(FIXTURE + 'Kinds.dpr.txt')));
  Assert.AreEqual('', Copy(CompileProgram(FFx, WIN64_BITS, 'Kinds', FFx.P('older') + ';' + TDLPaths.Repo('tests\fieldrepo\ormgen'), 'outkinds'), 1, MSG_LEN));
  Assert.Contains(StartProgram(FFx, 'outkinds', 'Kinds', []), 'ALL OK');
end;

procedure TDLV290Fev29bTest.G1_OffIsTheOldOutput;
begin
  Generate('plain', []);
  Generate('off', [EVENTS, 'off']);
  Assert.AreEqual(Snapshot('plain'), Snapshot('off'));
  Assert.IsFalse(Snapshot('plain').Contains('EventRow'), 'no option: no event code');
  Assert.IsFalse(TFile.Exists(FFx.P('off\uMicFieldEvents.PAS')));
  Assert.Contains(Snapshot(ORM_DIR), 'EventRow');
end;

procedure TDLV290Fev29bTest.G2_StreamUnchanged;

  function Regions(const pDir: string): string;
  begin
    var Parts: TArray<string>:= nil;
    var Region: TRegEx:= TRegEx.Create('(?s)\{\$REGION ''DB-RAD (\w+)[^'']*''\}.*?\{\$ENDREGION ''DB-RAD \1''\}');
    for var FileName: string in [ORDER_UNIT, ORDER_INTERFACE, ORDER_SERVER, 'uPARCEL.PAS'] do
      for var M: TMatch in Region.Matches(Orm(FileName, pDir)) do
        Parts:= Parts + [M.Value];
    Result:= string.Join('', Parts);
  end;

begin
  Generate('plain', []);
  Assert.Contains(Regions('plain'), 'DB-RAD 18');
  Assert.AreEqual(Regions('plain'), Regions(ORM_DIR));
end;

procedure TDLV290Fev29bTest.G3_SidesDecide;
begin
  var Server: string:= Orm(ORDER_SERVER);
  for var Line: string in ['class procedure QTYValidate(Sender: TField); static;', 'class procedure ValidateQTY(const pObj: ImcDEMO_ORDER); static;',
    'class procedure ValidateRow(const pObj: ImcDEMO_ORDER); static;', 'class procedure TITLEChange(Sender: TField); static;',
    'class procedure TITLEGetText(Sender: TField; var Text: string; DisplayText: Boolean); static;', 'class procedure TITLEBeforePost(DataSet: TDataSet); static;',
    'Several threads can run them at once'] do
    Assert.Contains(Server, Line);
  Assert.IsFalse(Server.Contains('only the client'), 'a client event');
  Assert.IsTrue(Server.IndexOf('  ValidateRow(pObj);') < Server.IndexOf('DB-RAD 9K'), 'the check comes before the key check');
  var Pas: string:= Orm(ORDER_UNIT);
  Assert.IsTrue(Pas.IndexOf('  NETCalc(DataSet);') < Pas.IndexOf('  AMOUNTCalc(DataSet);'), 'AMOUNT reads NET');
  Assert.IsTrue(Pas.IndexOf('  NETCalc(DataSet);') > 0);
  Assert.IsFalse(Pas.Contains('HINTCalc'), 'a calculation of the client');
  Assert.Contains(Orm(ORDER_INTERFACE), 'function CalcAMOUNT: Currency;');
end;

procedure TDLV290Fev29bTest.G4_UserInterfaceWarning;
begin
  var Server: string:= Orm(ORDER_SERVER);
  Assert.Contains(Server, 'ShowMessage(''Check the price'')');
  Assert.IsTrue(TRegEx.IsMatch(Server, '// On a server: the code uses ShowMessage\.\r\nclass procedure TDataService_DEMO_ORDER_SERVER\.PRICEValidate\('), Server);
  Assert.Contains(Update([EVENTS, 'on']).Both, ORDER_SERVER + ': WARNING, PRICE.OnValidate runs on the server: the code uses ShowMessage');
end;

procedure TDLV290Fev29bTest.G5_OtherTableRefused;
begin
  var R: TDLProcResult:= Repo(['gen-dataservice', '--code-dir', FFx.P(ORM_DIR), '--server-dir', FFx.P(ORM_DIR), '--base-units', 'on', '--table', 'DEMO_ORDER',
    '--apply', '--no-manifest', '--no-backup', EVENTS, 'on']);
  Assert.AreEqual(1, R.ExitCode, R.Both);
  Assert.Contains(R.Both, 'REFUSED region DEMO_ORDER.Event.BIG.OnValidate, not generated: the code reads fields of other tables (');
  Assert.IsFalse(Orm(ORDER_SERVER).Contains('BIGValidate'));
end;

procedure TDLV290Fev29bTest.G6_PlainTable;
begin
  for var FileName: string in ['uDEMO_PLAIN.PAS', 'iDEMO_PLAIN.PAS', 'uDEMO_PLAIN_SERVER.PAS'] do
    Assert.IsFalse(Orm(FileName).Contains('DLFR'), FileName);
end;

procedure TDLV290Fev29bTest.G7_GridEvent;
begin
  Sql('INSERT INTO DL_LAYOUT_EVENTS (TABLE_NAME, FIELD_NAME, LAYOUT_TYPE, EVENT_NAME, EVENT_CODE) VALUES (''DEMO_ORDER'', ''QTY'', ''DBTable'', ' +
    '''OnGetDataText'', ''AText := {{QTY}}.AsString;'')');
  Ok(['event-side', '--set', 'DEMO_ORDER.QTY.OnGetDataText=server']);
  Update([EVENTS, 'on']);
  var Server: string:= Orm(ORDER_SERVER);
  Assert.Contains(Server, 'class procedure QTYGetDataText(pRow: TDataSet; Sender: TcxCustomGridTableItem; ARecordIndex: Integer; var AText: string); static;');
  Assert.Contains(Server, 'AText := pRow.FieldByName(''QTY'').AsString;');
  Assert.IsTrue(TRegEx.IsMatch(Server, '(?s)uses[^;]*\bcxGridCustomTableView\b'), 'the unit of its parameters');
end;

procedure TDLV290Fev29bTest.G8_ChainOfRefusals;
begin
  Sql('UPDATE DL_FIELDS_INFO SET CALC_BODY = ''{{NET}}.AsCurrency := Length({{HINT}}.AsString);'' WHERE FIELD_NAME = ''NET''');
  var R: TDLProcResult:= Update([EVENTS, 'on']);
  Assert.Contains(R.Both, 'DEMO_ORDER.Calc.NET.OnCalcFields, not generated: the code reads HINT: HINT is a calculated field of the client only');
  Assert.Contains(R.Both, 'DEMO_ORDER.Calc.AMOUNT.OnCalcFields, not generated: the code reads NET: NET is a calculated field that is not generated');
  Assert.IsFalse(Orm(ORDER_UNIT).Contains('CalcFields'), 'no calculation is left');
  Assert.Contains(Orm(ORDER_UNIT), 'EventRow');
  Assert.Contains(Orm(ORDER_SERVER), 'QTYValidate');
end;

procedure TDLV290Fev29bTest.G9_Cycle;
begin
  Sql('UPDATE DL_FIELDS_INFO SET CALC_BODY = ''{{NET}}.AsCurrency := {{AMOUNT}}.AsCurrency;'' WHERE FIELD_NAME = ''NET''');
  var R: TDLProcResult:= Update([EVENTS, 'on']);
  Assert.Contains(R.Both, 'calc cycle ');
  Assert.IsFalse(Orm(ORDER_UNIT).Contains('NETCalc'));
end;

procedure TDLV290Fev29bTest.G11_DatasetEvent;
const
  ROW = 'INSERT INTO DL_DATASET_EVENTS (OWNER_NAME, EVENT_NAME, EVENT_CODE, FIELD_NAMES, NOTE) VALUES (''%s'', ''%s'', ''%s'', ''%s'', ''%s'')'#10;
begin
  Sql(Format(ROW, ['DEMO_ORDER', 'BeforePost', 'if {{QTY}}.AsInteger > 900 then raise Exception.Create(''''Too many'''');', 'QTY', '']) +
    Format(ROW, ['DEMO_ORDER', 'OnPostError', 'Action := daAbort;', '', '']) +
    Format(ROW, ['@demo.quJoin', 'BeforePost', 'if {{OTHER}}.AsInteger > 7 then Abort;', 'OTHER', 'a query over several tables']));
  var R: TDLProcResult:= Update([EVENTS, 'on']);
  var Server: string:= Orm(ORDER_SERVER);
  Assert.Contains(Server, EVENT_MARK + 'Event.DataSet.Dataset.BeforePost');
  Assert.Contains(Server, 'if DataSet.FieldByName(''QTY'').AsInteger > 900 then raise Exception.Create(''Too many'');');
  Assert.Contains(Server, 'BeforePostOfDataset(const pObj: ImcDEMO_ORDER)');
  Assert.IsFalse(Server.Contains('daAbort'), 'a client event stays out');
  Assert.IsFalse(Server.Contains('OTHER'), 'nothing of the dataset without a table');
  Assert.Contains(R.Both, '@demo.quJoin.BeforePost');
  Assert.Contains(R.Both, 'a query over several tables');
end;
procedure TDLV290Fev29bTest.G10_ViewEvent;
begin
  Sql('INSERT INTO DL_GRID_VIEW_EVENTS (FORM_NAME, VIEW_NAME, EVENT_NAME, TABLE_NAME, EVENT_CODE) VALUES (''frmDemo'', ''gvOrder'', ''OnCustomDrawCell'', ' +
    '''DEMO_ORDER'', ''ADone := False;'')');
  Assert.IsFalse(Update([EVENTS, 'on']).Both.Contains('gvOrder'), 'control: a client event');
  Ok(['event-side', '--set', 'frmDemo.gvOrder.OnCustomDrawCell=server']);
  Assert.Contains(Update([EVENTS, 'on']).Both, 'frmDemo.gvOrder.OnCustomDrawCell is marked server and belongs to a grid view of a form');
end;

procedure TDLV290Fev29bTest.U1_NothingToDo;
begin
  var Before: string:= Snapshot(ORM_DIR);
  Assert.Contains(Update([EVENTS, 'on']).Both, NOTHING_CHANGED);
  Assert.AreEqual(Before, Snapshot(ORM_DIR));
end;

procedure TDLV290Fev29bTest.U2_Renewed;
begin
  Sql('UPDATE DL_FIELDS_INFO SET ONVALIDATE_BODY = ''if {{QTY}}.AsInteger < 5 then raise Exception.Create(''''At least 5'''');'' WHERE FIELD_NAME = ''QTY''');
  Ok(['event-side', '--set', 'DEMO_ORDER.TITLE.OnGetText=client']);
  Update([EVENTS, 'on']);
  var Server: string:= Orm(ORDER_SERVER);
  Assert.Contains(Server, 'At least 5');
  Assert.IsFalse(Server.Contains(QTY_CODE));
  Assert.IsFalse(Server.Contains('GetText'), 'the event went to the client');
  Assert.Contains(Update([EVENTS, 'on']).Both, NOTHING_CHANGED);
end;

procedure TDLV290Fev29bTest.U3_HandEditKept;
const
  EXIT_REGIONS_KEPT = 4;
begin
  Replace(ORDER_SERVER, QTY_CODE, HAND_CODE);
  var R: TDLProcResult:= Update([EVENTS, 'on']);
  Assert.AreEqual(EXIT_REGIONS_KEPT, R.ExitCode, R.Both);
  Assert.Contains(R.Both, ORDER_SERVER + ': REFUSED region ' + QTY_REGION + ', hand-edited');
  Assert.Contains(Orm(ORDER_SERVER), HAND_CODE);
  { the event is gone from the repository: the method stays, declared, and the check of a row leaves it out }
  Sql('UPDATE DL_FIELDS_INFO SET ONVALIDATE_BODY = NULL WHERE FIELD_NAME = ''QTY''');
  Update([EVENTS, 'on']);
  Assert.Contains(Orm(ORDER_SERVER), HAND_CODE);
  Assert.Contains(Orm(ORDER_SERVER), 'class procedure QTYValidate(Sender: TField); static;');
  Assert.IsFalse(Orm(ORDER_SERVER).Contains('QTYValidate(Row'));
  Update([EVENTS, 'on', '--overwrite-edited', QTY_REGION.ToUpper]);
  Assert.IsFalse(Orm(ORDER_SERVER).Contains(HAND_CODE));
end;

procedure TDLV290Fev29bTest.U4_HandCodeKept;
const
  HAND_METHOD = 'procedure TDataService_DEMO_ORDER_SERVER.ByHand;'#13#10'begin'#13#10'  { mine }'#13#10'end;'#13#10#13#10;
  HAND_DECLARATION = '    procedure ByHand;'#13#10;
begin
  Replace(ORDER_SERVER, 'procedure TDataService_DEMO_ORDER_SERVER.SaveKeys', HAND_METHOD + 'procedure TDataService_DEMO_ORDER_SERVER.SaveKeys');
  Replace(ORDER_SERVER, '  public'#13#10'    /// <summary>The service', '  public'#13#10 + HAND_DECLARATION + '    /// <summary>The service');
  Sql('UPDATE DL_FIELDS_INFO SET ONVALIDATE_BODY = ''Abort;'' WHERE FIELD_NAME = ''PRICE''');
  Update([EVENTS, 'on']);
  var Server: string:= Orm(ORDER_SERVER);
  Assert.IsFalse(Server.Contains('Check the price'), 'control: the unit was written');
  Assert.Contains(Server, HAND_METHOD);
  Assert.Contains(Server, HAND_DECLARATION);
  Update([EVENTS, 'off']);
  Assert.Contains(Orm(ORDER_SERVER), HAND_METHOD);
  Assert.Contains(Orm(ORDER_SERVER), HAND_DECLARATION);
end;

procedure TDLV290Fev29bTest.U5_NoOptionKeeps;
begin
  var Before: string:= Snapshot(ORM_DIR);
  Sql('UPDATE DL_FIELDS_INFO SET ONVALIDATE_BODY = ''Abort;'' WHERE FIELD_NAME = ''PRICE''');
  Update([]);
  Assert.AreEqual(Before, Snapshot(ORM_DIR));
end;

procedure TDLV290Fev29bTest.U6_OffRemoves;
begin
  Generate('plain', []);
  var Changed: string:= Orm(ORDER_SERVER).Replace(QTY_CODE, HAND_CODE);
  var Generated: string:= Orm(ORDER_SERVER);
  PutOrm(ORDER_SERVER, Changed);
  var Before: string:= Snapshot(ORM_DIR);
  var R: TDLProcResult:= Update([EVENTS, 'off', '--table', 'DEMO_ORDER']);
  Assert.Contains(R.Both, 'was changed by hand');
  Assert.AreEqual(Before, Snapshot(ORM_DIR), 'all units of the table or none');
  PutOrm(ORDER_SERVER, Generated);
  Update([EVENTS, 'off']);
  Assert.IsFalse(Orm(ORDER_SERVER).Contains(EVENT_MARK));
  { only units in the uses clause are left }
  var Implementation_: string:= Orm(ORDER_UNIT);
  Assert.AreEqual(Orm(ORDER_UNIT, 'plain').Substring(Orm(ORDER_UNIT, 'plain').IndexOf('{$M+}')), Implementation_.Substring(Implementation_.IndexOf('{$M+}')));
end;

procedure TDLV290Fev29bTest.U7_AddedLater;
begin
  var WithEvents: string:= Orm(ORDER_SERVER);
  TDirectory.Delete(FFx.P(ORM_DIR), True);
  Generate(ORM_DIR, []);
  Assert.IsFalse(Orm(ORDER_SERVER).Contains(EVENT_MARK));
  Update([EVENTS, 'on']);
  Assert.AreEqual(WithEvents, Orm(ORDER_SERVER));
  Assert.IsTrue(TFile.Exists(FFx.P(ORM_DIR + '\uMicFieldEvents.PAS')));
end;

procedure TDLV290Fev29bTest.U8_SharedRegionEdited;
begin
  Replace(ORDER_SERVER, '    PRICEValidate(Row', '    // mine'#13#10'    PRICEValidate(Row');
  var Before: string:= Orm(ORDER_SERVER);
  Sql('UPDATE DL_FIELDS_INFO SET ONVALIDATE_BODY = NULL WHERE FIELD_NAME = ''PRICE''');
  var R: TDLProcResult:= Update([EVENTS, 'on']);
  Assert.Contains(R.Both, ORDER_SERVER + ': REFUSED, the event code of the unit is left as it is: region DEMO_ORDER.Event.Row');
  Assert.AreEqual(Before, Orm(ORDER_SERVER));
end;

procedure TDLV290Fev29bTest.N1_FreshUnitKeepsHandEdit;
begin
  Replace(ORDER_SERVER, QTY_CODE, HAND_CODE);
  Generate(ORM_DIR, [EVENTS, 'on']);
  Assert.Contains(Orm(ORDER_SERVER), HAND_CODE);
  Assert.Contains(Orm(ORDER_SERVER), 'class procedure QTYValidate(Sender: TField); static;');
  Generate(ORM_DIR, [EVENTS, 'off']);
  Assert.Contains(Orm(ORDER_SERVER), HAND_CODE);
end;

procedure TDLV290Fev29bTest.N2_FreshUnitNeedsAnAnswer;
begin
  var Before: string:= Orm(ORDER_SERVER) + Orm(ORDER_UNIT);
  var R: TDLProcResult:= Repo(['gen-dataservice', '--code-dir', FFx.P(ORM_DIR), '--server-dir', FFx.P(ORM_DIR), '--base-units', 'on', '--apply', '--no-manifest', '--no-backup']);
  Assert.Contains(R.Both, 'have stored event code; give --field-events on to renew it or --field-events off to remove it');
  Generate(ORM_DIR, []);
  Assert.AreEqual(Before, Orm(ORDER_SERVER) + Orm(ORDER_UNIT));
  Generate(ORM_DIR, [EVENTS, 'off']);
  Assert.IsFalse(Orm(ORDER_SERVER).Contains(EVENT_MARK));
end;

procedure TDLV290Fev29bTest.N3_LostLines;
const
  LOST = ' line(s) of the unit are not in the fresh one';

  function Again: string;
  begin
    Result:= Repo(['gen-dataservice', '--code-dir', FFx.P(ORM_DIR), '--server-dir', FFx.P(ORM_DIR), '--base-units', 'on', EVENTS, 'on']).Both;
  end;

begin
  Assert.IsFalse(Again.Contains(LOST), 'a unit nobody has changed');
  Replace(ORDER_SERVER, 'implementation'#13#10, 'implementation'#13#10#13#10'{ mine }'#13#10);
  Assert.Contains(Again, ORDER_SERVER + ': WARNING, 1' + LOST);
end;

procedure TDLV290Fev29bTest.IndexShared(const pUnitText: string);
const
  PROJECT = '<?xml version="1.0"?><Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>Demo.dpr</MainSource>' +
    '</PropertyGroup><ItemGroup><DelphiCompile Include="Demo.dpr"><MainSource>MainSource</MainSource></DelphiCompile>' +
    '<DCCReference Include="uShared.pas"/></ItemGroup></Project>';
begin
  FFx.Put('uShared.pas', pUnitText);
  FFx.Put('Demo.dpr', 'program Demo;'#13#10#13#10'uses'#13#10'  uShared in ''uShared.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10);
  FFx.Put('Demo.dproj', PROJECT);
  var R: TDLProcResult:= TT3.Go(FFx, ['index', '--project', FFx.P('Demo.dproj'), '--db', FFx.P(INDEX_FILE)]);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

procedure TDLV290Fev29bTest.V1_UnitVariable(const pBody: string; pCount: Integer);
const
  SHARED = 'unit uShared;'#13#10#13#10'interface'#13#10#13#10'var'#13#10'  GCount: Integer;'#13#10#13#10'threadvar'#13#10'  GOfThread: Integer;'#13#10#13#10 +
    'const'#13#10'  CLimit = 5;'#13#10'{$J+}'#13#10'  CState: Integer = 0;'#13#10'{$J-}'#13#10#13#10'implementation'#13#10#13#10'var'#13#10 +
    '  GHidden: Integer;'#13#10#13#10'end.'#13#10;
begin
  IndexShared(SHARED);
  Sql('UPDATE DL_FIELDS_INFO SET ONVALIDATE_BODY = ' + QuotedStr(pBody) + ' WHERE FIELD_NAME = ''QTY''');
  var R: TDLProcResult:= Update([EVENTS, 'on', '--db', FFx.P(INDEX_FILE)]);
  Assert.AreEqual(pCount, TRegEx.Matches(R.Both, ': WARNING, QTY\.OnValidate uses .* of unit uShared \(.*uShared\.pas:\d+\)').Count, R.Both);
  Assert.IsFalse(R.Both.Contains('did not run'), 'the index was asked');
  if pCount > 0 then
    Assert.IsTrue(TRegEx.IsMatch(Orm(ORDER_SERVER), '(?s)uses[^;]*\buShared\b'), 'its unit is listed');
end;

procedure TDLV290Fev29bTest.V2_NoIndex;
begin
  Assert.Contains(Update([EVENTS, 'on']).Both, WARNED + 'field events: WARNING, the check for variables of a unit did not run: no project index (--db)');
end;

procedure TDLV290Fev29bTest.V3_IsNull;
begin
  Sql('UPDATE DL_FIELDS_INFO SET ONVALIDATE_BODY = ''if {{QTY}}.IsNull or {{TITLE}}.IsNull then Abort;'' WHERE FIELD_NAME = ''QTY''');
  var R: TDLProcResult:= Update([EVENTS, 'on']);
  Assert.Contains(R.Both, 'WARNING, QTY.OnValidate asks QTY.IsNull');
  Assert.IsFalse(R.Both.Contains('asks TITLE.IsNull'));
end;

procedure TDLV290Fev29bTest.R1_ReadBackFindsNothing;
const
  OLDER_DIR = 'older';
  NEW_PROPERTY = '    property NOTED: Integer read GetNOTED write SetNOTED;';
begin
  Assert.Contains(Orm(ORDER_UNIT), EVENT_MARK, 'control: the class has event methods');
  { the units with both stream forms }
  TDirectory.CreateDirectory(FFx.P(OLDER_DIR));
  Repo(['gen-orm', '--code-dir', FFx.P(OLDER_DIR), '--apply', '--no-manifest', '--no-backup', EVENTS, 'on']);
  Assert.Contains(Orm(ORDER_UNIT, OLDER_DIR), EVENT_MARK, 'control: the older form too');
  for var Dir: string in [ORM_DIR, OLDER_DIR] do
  begin
    var R: TDLProcResult:= Repo(['read-orm', '--code-dir', FFx.P(Dir)]);
    Assert.AreEqual(0, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
    Assert.IsTrue(R.Both.Contains('0 changes, 0 blocked, 0 unchecked'), Dir + ': ' + Copy(R.Both, 1, MSG_LEN));
    for var Note: string in ['removed: ', 'not read: ', 'no unit: '] do
      Assert.IsFalse(R.Both.Contains(Note), Dir + ': ' + Copy(R.Both, 1, MSG_LEN));
  end;
  var Old: TMatch:= TRegEx.Match(Orm(ORDER_UNIT), '(?mi)^ *property QTY\b.*$');
  Assert.IsTrue(Old.Success);
  Replace(ORDER_UNIT, Old.Value, NEW_PROPERTY + sLineBreak + Old.Value);
  Assert.Contains(Repo(['read-orm', '--code-dir', FFx.P(ORM_DIR)]).Both, 'DEMO_ORDER|NOTED:');
end;

procedure TDLV290Fev29bTest.E1_Usage;
begin
  Assert.AreEqual(1, Update([EVENTS, 'maybe']).ExitCode);
  Assert.Contains(Update([EVENTS, 'maybe']).Both, '--field-events takes on or off');
  var R: TDLProcResult:= Repo(['adopt-regions', '--code-dir', FFx.P(ORM_DIR), EVENTS, 'on']);
  Assert.AreNotEqual(0, R.ExitCode);
  Assert.Contains(R.Both, 'does not take it');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290Fev29bTest);

end.
