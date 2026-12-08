unit DLT.T3s10.V165OrmtcEnumBytetag;

/// <summary>Twin of run_v165_ORMTC_enum_bytetag.ps1 (1.65 lane ORMT-C, ORM3 enum tool E3): `repo alter-table --to-bytetag` plans the move of CHAR(1) / SMALLINT enum columns to D_BYTETAG (BINARY(1)) as reviewable isql scripts and never runs DDL. The verb runs on the fixture tests\fixtures\v165\ormtc\candidates.json: exit codes 0 / 1 / 2, the three files, --select ids and file, --apply / --connection refused, an unmapped database value refused. No database is opened anywhere.</summary>
/// <remarks>12 of the runner's 14 checks -> 12 tests, 1:1 (ids = the runner's Check names; the V-12 check keeps its place after V-9). PARTIAL: H-0 / H-1 compile tests\fixtures\v165\ormtc\EnumAlterTests.dpr (the planner unit and the enum-gen unit) with dcc64 and run it; they need RAD Studio and stay in the runner. Every engine call is a SPAWNED engine (DLT.T3s10.Common TT10, stdout and stderr merged as the runner's 2&gt;&amp;1); output folders and the --select file are scratch (TC4Fx). Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_ORMTC_enum_bytetag.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165OrmtcEnumBytetagTest = class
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
    procedure T1OrmtcCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T3s10.Common;

const
  FIXTURE_REL = 'tests\fixtures\v165\ormtc\';
  MAP2 = 'ORDERS.STATUS;TESTS.LEVEL';
  ID_V1 = 'V-1 default selection: exit 1 (drop-old-column BLOCKED), no --repo needed';
  ID_V2 = 'V-2 alter.sql, rollback.sql, report.txt written';
  ID_V3 = 'V-3 the script carries the CASE map and no DROP of the old column';
  ID_V4 = 'V-4 the report is printed with its summary line';
  ID_V5 = 'V-5 --select ids takes the BLOCKED drops: exit 0, DROP + rename in the script';
  ID_V6 = 'V-6 --select <file> gives the same script as the id list';
  ID_V7 = 'V-7 --apply is refused (exit 2), nothing written';
  ID_V8 = 'V-8 --connection is refused (exit 2), nothing written';
  ID_V9 = 'V-9 an unmapped database value: exit 2, REFUSED in the report';
  ID_V12 = 'V-12 refusals: only report.txt is written, no alter.sql / rollback.sql, and the exit is non-zero';
  ID_V10 = 'V-10 no --in: exit 2';
  ID_V11 = 'V-11 an input that is not enum-candidates/1: exit 2';

/// <summary>A file's text, '' when the file is absent (the runner's `if (Test-Path ..) { ReadAllText } else { '' }`).</summary>
function TextOrEmpty(const pFile: string): string;
begin
  Result:= (if TFile.Exists(pFile) then TFile.ReadAllText(pFile) else '');
end;

procedure TDLT3s10V165OrmtcEnumBytetagTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s10ormtc');
  try
    var Json: string:= TDLPaths.Repo(FIXTURE_REL + 'candidates.json');
    var O1: string:= Fx.P('cli1');
    var R: TOrmRun:= TT10.Run(Fx, ['repo', 'alter-table', '--to-bytetag', '--in', Json, '--map', MAP2, '--output', O1]);
    FRec.Add(ID_V1, R.Code = 1, '(rc ' + IntToStr(R.Code) + ') ' + R.Out);
    FRec.Add(ID_V2, TFile.Exists(O1 + '\alter.sql') and TFile.Exists(O1 + '\rollback.sql') and TFile.Exists(O1 + '\report.txt'));
    var Sql1: string:= TextOrEmpty(O1 + '\alter.sql');
    FRec.Add(ID_V3, Sql1.Contains('WHEN ''A'' THEN X''41''') and Sql1.Contains('WHEN -1 THEN X''FF''') and not Sql1.Contains('DROP STATUS;'), Sql1);
    FRec.Add(ID_V4, C4Rx(R.Out, 'summary: columns=2 changes=4 selected=2 blocked-unselected=2 refused=0'), R.Out);
    var O2: string:= Fx.P('cli2');
    R:= TT10.Run(Fx, ['repo', 'alter-table', '--to-bytetag', '--in', Json, '--map', MAP2, '--select', 'all,drop-old-column:ORDERS.STATUS,drop-old-column:TESTS.LEVEL', '--output', O2]);
    var Sql2: string:= TextOrEmpty(O2 + '\alter.sql');
    FRec.Add(ID_V5, (R.Code = 0) and Sql2.Contains('ALTER TABLE ORDERS DROP STATUS;') and Sql2.Contains('ALTER COLUMN LEVEL_BT TO LEVEL;'), '(rc ' + IntToStr(R.Code) + ') ' + R.Out);
    Fx.Put('select.txt', 'all'#13#10'drop-old-column:ORDERS.STATUS'#13#10'drop-old-column:TESTS.LEVEL'#13#10);
    var O3: string:= Fx.P('cli3');
    R:= TT10.Run(Fx, ['repo', 'alter-table', '--to-bytetag', '--in', Json, '--map', MAP2, '--select', Fx.P('select.txt'), '--output', O3]);
    var Sql3: string:= TextOrEmpty(O3 + '\alter.sql');
    FRec.Add(ID_V6, (R.Code = 0) and (Sql3 = Sql2) and (Sql3 <> ''), '(rc ' + IntToStr(R.Code) + ')');
    var O4: string:= Fx.P('cli4');
    R:= TT10.Run(Fx, ['repo', 'alter-table', '--to-bytetag', '--in', Json, '--map', 'ORDERS.STATUS', '--output', O4, '--apply']);
    FRec.Add(ID_V7, (R.Code = 2) and not TDirectory.Exists(O4) and C4Rx(R.Out, 'never runs DDL'), '(rc ' + IntToStr(R.Code) + ') ' + R.Out);
    R:= TT10.Run(Fx, ['repo', 'alter-table', '--to-bytetag', '--in', Json, '--map', 'ORDERS.STATUS', '--output', O4, '--connection', 'Database=C:\nope.fdb;User=SYSDBA;Password=x']);  // dl:ok hardcoded-connection-string@4c48 -- REVIEWED 2026-12-06 DTEST3: fixture argument text the runner passes to a refusal check (the engine must refuse it; no database exists at that path)
    FRec.Add(ID_V8, (R.Code = 2) and not TDirectory.Exists(O4), '(rc ' + IntToStr(R.Code) + ') ' + R.Out);
    var O5: string:= Fx.P('cli5');
    R:= TT10.Run(Fx, ['repo', 'alter-table', '--to-bytetag', '--in', Json, '--map', 'ITEMS.FLAG', '--output', O5]);
    FRec.Add(ID_V9, (R.Code = 2) and C4Rx(R.Out, 'REFUSED ITEMS.FLAG.*Z=1'), '(rc ' + IntToStr(R.Code) + ') ' + R.Out);
    FRec.Add(ID_V12, not TFile.Exists(O5 + '\alter.sql') and not TFile.Exists(O5 + '\rollback.sql') and TFile.Exists(O5 + '\report.txt') and C4Rx(R.Out, 'NOT written'), R.Out);
    R:= TT10.Run(Fx, ['repo', 'alter-table', '--to-bytetag', '--map', 'ORDERS.STATUS', '--output', O5]);
    FRec.Add(ID_V10, (R.Code = 2) and C4Rx(R.Out, 'give --in'), '(rc ' + IntToStr(R.Code) + ') ' + R.Out);
    R:= TT10.Run(Fx, ['repo', 'alter-table', '--to-bytetag', '--in', TDLPaths.Repo(FIXTURE_REL + 'EnumAlterTests.dpr'), '--map', 'ORDERS.STATUS', '--output', O5]);
    FRec.Add(ID_V11, (R.Code = 2) and C4Rx(R.Out, 'not a enum-candidates/1'), '(rc ' + IntToStr(R.Code) + ') ' + R.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s10V165OrmtcEnumBytetagTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165OrmtcEnumBytetagTest.T1OrmtcCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OrmtcCheck', [ID_V1, ID_V2, ID_V3, ID_V4, ID_V5, ID_V6, ID_V7, ID_V8, ID_V9, ID_V12, ID_V10, ID_V11]);
  TDUnitX.RegisterTestFixture(TDLT3s10V165OrmtcEnumBytetagTest);

end.
