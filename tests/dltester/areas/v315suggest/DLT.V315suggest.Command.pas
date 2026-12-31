unit DLT.V315suggest.Command;

/// <summary>2.14: `repo suggest-by-name` over a small repository: the plan, --select, --undo, JSON, the source of an accepted value, and the
/// line `repo refresh-schema` prints for new columns.</summary>
/// <remarks>Spec: docs\wiki\repo-suggest-by-name.md. Category v315suggest.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>The command.</summary>
  [TestFixture]
  [Category('v315suggest')]
  TDLV315SuggestCommandTest = class
  strict private
    FDir: string;
    FRepo: string;
    function Run(const pMore: array of string): TDLRunResult;
    function Select(const pLines: string; const pMore: array of string): TDLRunResult;
    function Value(const pSql: string): string;
    procedure Exec(const pSql: string);
    procedure Fill(const pName: string; pVersion: Integer);
    function Dump: string;
    function Backups: Integer;
  public
    /// <summary>ORDERS and PARTS agree on OPERID and differ on REASON; NEWTAB has neither caption nor width.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The plan: offered and shown values with their tables, a plan id, no format; nothing is written.</summary>
    [Test] procedure P1_Plan;
    /// <summary>--json: one document in the form of the other plans, nothing checked, with offer, choice and tables.</summary>
    [Test] procedure P2_Json;
    /// <summary>--apply without a choice is refused with exit code 2 and writes nothing.</summary>
    [Test] procedure A1_ApplyNeedsAChoice;
    /// <summary>--select writes the chosen value, only it, and its source into DL_FIELD_PROVENANCE; a text backup is made.</summary>
    [Test] procedure A2_Select;
    /// <summary>A written value is the column's own: another caption in the other tables does not change it, and it is not suggested again.
    /// </summary>
    [Test] procedure A3_OwnValue;
    /// <summary>--dry-run beside --select writes nothing; two values for one column are refused with exit code 2.</summary>
    [Test] procedure A4_DryRunAndConflict;
    /// <summary>--undo gives the last run back, then the one before it, then there is none.</summary>
    [Test] procedure U1_UndoTwice;
    /// <summary>A value changed since stays; --undo --dry-run writes nothing.</summary>
    [Test] procedure U2_ChangedSince;
    /// <summary>A property text that is neither caption nor width is refused; it never becomes a part of a statement.</summary>
    [Test] procedure U3_ForeignProperty;
    /// <summary>A repository older than schema 10 shows the plan and refuses to be written.</summary>
    [Test] procedure O1_OldRepository;
    /// <summary>refresh-schema names the command when a new column has an offered value, and only then; it sets nothing.</summary>
    [Test] procedure H1_NewColumn;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.Variants,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.TextBackup,
  DLT.WorkDir;

const
  NL = #13#10;
  CAPTION_OF_NEW = 'SELECT "DISPLAY_LABEL" FROM "DL_FIELDS_INFO" WHERE "TABLE_NAME" = ''NEWTAB'' AND "FIELD_NAME" = ''OPERID''';
  WIDTH_OF_NEW = 'SELECT "DISPLAY_WIDTH" FROM "DL_FIELDS_INFO" WHERE "TABLE_NAME" = ''NEWTAB'' AND "FIELD_NAME" = ''OPERID''';
  SOURCES = 'SELECT COUNT(*) FROM "DL_FIELD_PROVENANCE"';
  { NEWTAB: 1 OPERID caption, 2 OPERID width, 3 and 4 REASON captions. }
  ID_CAPTION = '1';
  ID_WIDTH = '2';

procedure TDLV315SuggestCommandTest.Fill(const pName: string; pVersion: Integer);

  procedure Column(const pTable, pField: string; pType: Integer; const pCaption: string; pWidth: Integer);
  begin
    Exec(Format('INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_TYPE", "DISPLAY_LABEL", "DISPLAY_WIDTH", "DISPLAY_FORMAT") ' +
      'VALUES (''%s'', ''%s'', %d, %s, %d, ''000'')', [pTable, pField, pType, if pCaption = '' then 'NULL' else '''' + pCaption + '''', pWidth]));
  end;

begin
  FRepo := TPath.Combine(FDir, pName);
  CreateRepository(FRepo, pVersion);
  Column('ORDERS', 'OPERID', 8, 'Operator', 12);
  Column('PARTS', 'OPERID', 8, 'Operator', 12);
  Column('ORDERS', 'REASON', 8, 'Why', 0);
  Column('PARTS', 'REASON', 8, 'Reason code', 0);
  Column('NEWTAB', 'OPERID', 8, '', 0);
  Column('NEWTAB', 'REASON', 8, '', 0);
  Exec('UPDATE "DL_FIELDS_INFO" SET "DISPLAY_FORMAT" = NULL WHERE "TABLE_NAME" = ''NEWTAB''');
end;

procedure TDLV315SuggestCommandTest.Setup;
begin
  FDir := TDLWorkDir.New('v315suggest');
  Fill('x.dlrepo', REPO_SCHEMA_VERSION);
end;

procedure TDLV315SuggestCommandTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV315SuggestCommandTest.Exec(const pSql: string);
var
  VConn: TFDConnection;
begin
  VConn := OpenRepository(FRepo, False);
  try
    VConn.ExecSQL(pSql);
  finally
    VConn.Free;
  end;
end;

function TDLV315SuggestCommandTest.Value(const pSql: string): string;
var
  VConn: TFDConnection;
begin
  VConn := OpenRepository(FRepo, True);
  try
    Result := VarToStr(VConn.ExecSQLScalar(pSql));
  finally
    VConn.Free;
  end;
end;

{ Every row of the repository as text. }
function TDLV315SuggestCommandTest.Dump: string;
var
  VConn: TFDConnection;
  VFile, VLine: string;
begin
  VFile := TPath.Combine(FDir, 'dump.txt');
  VConn := OpenRepository(FRepo, True);
  try
    BackupRepository(VConn, VFile);
  finally
    VConn.Free;
  end;
  Result := '';
  for VLine in TFile.ReadAllLines(VFile) do
    if not VLine.StartsWith('#') then // the header has the time
      Result := Result + VLine + NL;
  TFile.Delete(VFile);
end;

function TDLV315SuggestCommandTest.Backups: Integer;
begin
  Result := Length(TDirectory.GetFiles(FDir, '*.before-suggest-by-name-*.txt'));
end;

function TDLV315SuggestCommandTest.Run(const pMore: array of string): TDLRunResult;
var
  VArgs: TArray<string>;
  VArg: string;
begin
  VArgs := ['repo', 'suggest-by-name', '--repo', FRepo];
  for VArg in pMore do
    VArgs := VArgs + [VArg];
  Result := TDLEngine.Run(VArgs, FDir);
end;

function PlanLine(const pPlan: string): string;
var
  VLine: string;
begin
  Result := '';
  for VLine in pPlan.Split([NL]) do
    if VLine.StartsWith('# plan ') then
      Exit(VLine);
end;

{ Runs the plan, writes its plan line and pLines into a file and runs --select with it. }
function TDLV315SuggestCommandTest.Select(const pLines: string; const pMore: array of string): TDLRunResult;
var
  VFile, VArg: string;
  VArgs: TArray<string>;
begin
  VFile := TPath.Combine(FDir, 'chosen.txt');
  TFile.WriteAllText(VFile, PlanLine(Run([]).StdOut) + NL + pLines.Replace(',', NL));
  VArgs := ['--select', VFile];
  for VArg in pMore do
    VArgs := VArgs + [VArg];
  Result := Run(VArgs);
end;

procedure TDLV315SuggestCommandTest.P1_Plan;
var
  VR: TDLRunResult;
  VBefore: string;
begin
  VBefore := Dump;
  VR := Run([]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdOut, '2 values offered, 2 only shown');
  Assert.Contains(VR.StdOut, '[1] update DL_FIELDS_INFO NEWTAB|OPERID DISPLAY_LABEL:  -> Operator' + NL + '  offered: 2 tables agree: ORDERS, PARTS');
  Assert.Contains(VR.StdOut, '[2] update DL_FIELDS_INFO NEWTAB|OPERID DISPLAY_WIDTH:  -> 12');
  Assert.Contains(VR.StdOut, 'DISPLAY_LABEL:  -> Why' + NL + '  only shown: one of 2 different values; in ORDERS');
  Assert.DoesNotContain(VR.StdOut, 'FORMAT');
  Assert.IsTrue(PlanLine(VR.StdOut) <> '', 'plan line');
  Assert.Contains(VR.StdOut, 'dry run: nothing written');
  Assert.AreEqual(VBefore, Dump);
  VR := Run(['--offers-only', '--table', 'NEWTAB']);
  Assert.Contains(VR.StdOut, '2 values offered, 0 only shown');
  VR := Run(['--table', 'ORDERS']);
  Assert.Contains(VR.StdOut, '0 values offered, 0 only shown');
end;

procedure TDLV315SuggestCommandTest.P2_Json;
var
  VR: TDLRunResult;
  VRoot: TJSONValue;
  VChanges: TJSONArray;
  VItem: TJSONValue;
begin
  VR := Run(['--json']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VRoot := TJSONObject.ParseJSONValue(Trim(VR.StdOut));
  try
    Assert.IsNotNull(VRoot, 'one document');
    VChanges := VRoot.GetValue<TJSONArray>('changeSet.changes');
    Assert.AreEqual<Integer>(4, VChanges.Count);
    for VItem in VChanges do
      Assert.IsFalse(VItem.GetValue<Boolean>('checked'), 'nothing is checked');
    Assert.IsTrue(VChanges[0].GetValue<Boolean>('offer'));
    Assert.AreEqual('PARTS', VChanges[0].GetValue<string>('tables[1]'));
    Assert.IsFalse(VChanges[2].GetValue<Boolean>('offer'));
    Assert.AreEqual(VChanges[2].GetValue<string>('choice'), VChanges[3].GetValue<string>('choice'));
    Assert.AreEqual(PlanLine(Run([]).StdOut), '# plan ' + VRoot.GetValue<string>('plan'));
  finally
    VRoot.Free;
  end;
end;

procedure TDLV315SuggestCommandTest.A1_ApplyNeedsAChoice;
var
  VR: TDLRunResult;
  VBefore: string;
begin
  VBefore := Dump;
  VR := Run(['--apply']);
  Assert.AreEqual<Integer>(2, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdErr, '--apply needs --select');
  Assert.AreEqual(VBefore, Dump);
end;

procedure TDLV315SuggestCommandTest.A2_Select;
var
  VR: TDLRunResult;
begin
  VR := Select(ID_CAPTION, ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdOut, 'replacing nothing with Operator in DL_FIELDS_INFO NEWTAB|OPERID DISPLAY_LABEL');
  Assert.Contains(VR.StdOut, 'applied: 1 values');
  Assert.AreEqual('Operator', Value(CAPTION_OF_NEW));
  Assert.AreEqual('0', Value(WIDTH_OF_NEW), 'not chosen');
  Assert.AreEqual('NEWTAB|OPERID|DISPLAY_LABEL|Operator|name|the same column name in ORDERS, PARTS|2|1|owner',
    Value('SELECT "TABLE_NAME" || ''|'' || "FIELD_NAME" || ''|'' || "PROPERTY" || ''|'' || "VALUE" || ''|'' || "ORIGIN_KIND" || ''|'' || ' +
    '"ORIGIN" || ''|'' || "VOTES" || ''|'' || "ALTERNATIVES" || ''|'' || "DECIDED_BY" FROM "DL_FIELD_PROVENANCE"'));
  Assert.AreEqual('1', Value(SOURCES));
  Assert.AreEqual<Integer>(1, Backups);
  VR := Select('all', []);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual('12', Value(WIDTH_OF_NEW), 'all = the offered ones');
  Assert.AreEqual('integer', Value(WIDTH_OF_NEW.Replace('"DISPLAY_WIDTH"', 'typeof("DISPLAY_WIDTH")')));
  Assert.AreEqual('2', Value(SOURCES), 'the shown captions of REASON are not among all');
end;

procedure TDLV315SuggestCommandTest.A3_OwnValue;
begin
  Assert.AreEqual<Integer>(0, Select(ID_CAPTION, []).ExitCode);
  Exec('UPDATE "DL_FIELDS_INFO" SET "DISPLAY_LABEL" = ''By'' WHERE "TABLE_NAME" IN (''ORDERS'', ''PARTS'') AND "FIELD_NAME" = ''OPERID''');
  Assert.AreEqual('Operator', Value(CAPTION_OF_NEW));
  Assert.DoesNotContain(Run([]).StdOut, 'NEWTAB|OPERID DISPLAY_LABEL');
end;

procedure TDLV315SuggestCommandTest.A4_DryRunAndConflict;
var
  VR: TDLRunResult;
  VBefore: string;
begin
  VBefore := Dump;
  VR := Select(ID_CAPTION, ['--dry-run']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VR := Select('3,4', []);
  Assert.AreEqual<Integer>(2, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdErr, 'choose one');
  Assert.AreEqual(VBefore, Dump);
  Assert.AreEqual<Integer>(0, Backups);
end;

procedure TDLV315SuggestCommandTest.U1_UndoTwice;
var
  VStart, VOne: string;
  VR: TDLRunResult;
begin
  VStart := Dump;
  Assert.AreEqual<Integer>(0, Select(ID_CAPTION, []).ExitCode);
  VOne := Dump;
  Assert.AreEqual<Integer>(0, Select('all', []).ExitCode);
  Assert.AreEqual('12', Value(WIDTH_OF_NEW));
  VR := Run(['--undo']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdOut, 'taken back: NEWTAB|OPERID|DISPLAY_WIDTH "12"');
  Assert.AreEqual(VOne, Dump, 'the first run is still there');
  Assert.AreEqual<Integer>(0, Run(['--undo']).ExitCode);
  Assert.AreEqual(VStart, Dump);
  VR := Run(['--undo']);
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdErr, 'no run to take back');
end;

procedure TDLV315SuggestCommandTest.U2_ChangedSince;
var
  VR: TDLRunResult;
  VBefore: string;
begin
  Assert.AreEqual<Integer>(0, Select('all', []).ExitCode);
  Exec('UPDATE "DL_FIELDS_INFO" SET "DISPLAY_LABEL" = ''Worker'' WHERE "TABLE_NAME" = ''NEWTAB'' AND "FIELD_NAME" = ''OPERID''');
  VBefore := Dump;
  VR := Run(['--undo', '--dry-run']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual(VBefore, Dump);
  VR := Run(['--undo', '--json']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdOut, '"takenBack":false');
  Assert.AreEqual('Worker', Value(CAPTION_OF_NEW));
  Assert.AreEqual('0', Value(WIDTH_OF_NEW));
  Assert.AreEqual('0', Value(SOURCES));
end;

procedure TDLV315SuggestCommandTest.U3_ForeignProperty;
const
  SET_PROPERTY = 'UPDATE "DL_FIELD_PROVENANCE" SET "PROPERTY" = ''DISPLAY_FORMAT" = ''''hit'''', "DISPLAY_LABEL''';
  FORMAT_HIT = 'SELECT COUNT(*) FROM "DL_FIELDS_INFO" WHERE "DISPLAY_FORMAT" = ''hit''';
var
  VR: TDLRunResult;
begin
  Assert.AreEqual<Integer>(0, Select(ID_CAPTION, []).ExitCode);
  Exec(SET_PROPERTY);
  VR := Run(['--undo']);
  Assert.AreEqual('0', Value(FORMAT_HIT));
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdErr, 'neither DISPLAY_LABEL nor DISPLAY_WIDTH');
  Assert.AreEqual('Operator', Value(CAPTION_OF_NEW));
end;

procedure TDLV315SuggestCommandTest.O1_OldRepository;
const
  OLD_VERSION = 9; // before DL_FIELD_PROVENANCE
var
  VR: TDLRunResult;
begin
  Fill('old.dlrepo', OLD_VERSION);
  VR := Run([]);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdOut, '2 values offered');
  VR := Select(ID_CAPTION, []);
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
  Assert.Contains(VR.StdErr, 'repo migrate --apply');
  Assert.AreEqual('', Value(CAPTION_OF_NEW));
end;

procedure TDLV315SuggestCommandTest.H1_NewColumn;
const
  HINT = 'repo suggest-by-name';
  DDL = 'CREATE TABLE ORDERS (OPERID INTEGER, REASON INTEGER);'#13#10'CREATE TABLE PARTS (OPERID INTEGER, REASON INTEGER);'#13#10 +
    'CREATE TABLE NEWTAB (OPERID INTEGER, REASON INTEGER);'#13#10;
var
  VR: TDLRunResult;
  VDdl: string;

  function Refresh(const pText: string): TDLRunResult;
  begin
    TFile.WriteAllText(VDdl, pText);
    Result := TDLEngine.Run(['repo', 'refresh-schema', '--repo', FRepo, '--ddl', VDdl, '--apply'], FDir);
    Assert.AreEqual<Integer>(0, Result.ExitCode, Result.Both);
  end;

begin
  VDdl := TPath.Combine(FDir, 'x.sql');
  VR := Refresh(DDL);
  Assert.DoesNotContain(VR.Both, HINT, 'no new column');
  VR := Refresh(DDL + 'CREATE TABLE LATER (REASON INTEGER);'#13#10);
  Assert.DoesNotContain(VR.Both, HINT, 'the tables differ');
  VR := Refresh(DDL + 'CREATE TABLE LATER (REASON INTEGER, OPERID INTEGER);'#13#10);
  Assert.Contains(VR.Both, 'other tables agree on 2 captions or widths');
  Assert.Contains(VR.Both, HINT);
  Assert.AreEqual('', Value(CAPTION_OF_NEW.Replace('NEWTAB', 'LATER')), 'nothing is set');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315SuggestCommandTest);

end.
