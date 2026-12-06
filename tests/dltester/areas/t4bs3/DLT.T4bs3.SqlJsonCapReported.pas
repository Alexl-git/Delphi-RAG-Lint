unit DLT.T4bs3.SqlJsonCapReported;

/// <summary>Twin of run_sql_json_cap_reported.ps1: the sql verb reports its row cap: default 200 rows with truncated=true, row_limit and total_rows in the JSON envelope and a stderr NOTE; --limit 0 prints everything; a short result is untouched; the text footer and --output behave the same.</summary>
/// <remarks>Same 18 checks as the runner (one test per Check line). A tiny dpr + unit project is written into the scratch folder and indexed with --project; each answer is a recursive CTE of 1226 or 150 rows. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_sql_json_cap_reported.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs3')]
  TDLT4bs3SqlJsonCapReportedTest = class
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
    procedure T1SqlJsonCapReportedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4bs3.Common;

procedure TDLT4bs3SqlJsonCapReportedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs3sqlcap');
  try
    Fx.Put('SqlCapU.pas', 'unit SqlCapU;' + #13#10#13#10 + 'interface' + #13#10#13#10 + 'procedure P;' + #13#10#13#10 + 'implementation' + #13#10#13#10 + 'procedure P;' + #13#10 + 'begin' + #13#10 + 'end;' + #13#10#13#10 + 'end.');
    Fx.Put('SqlCap.dpr', 'program SqlCap;' + #13#10#13#10 + 'uses' + #13#10 + '  SqlCapU in ''SqlCapU.pas'';' + #13#10#13#10 + 'begin' + #13#10 + '  P;' + #13#10 + 'end.');
    var Cte1226: string:= 'WITH RECURSIVE n(x) AS (SELECT 1 UNION ALL SELECT x + 1 FROM n WHERE x < 1226) SELECT x FROM n';
    var Cte150: string:= 'WITH RECURSIVE n(x) AS (SELECT 1 UNION ALL SELECT x + 1 FROM n WHERE x < 150) SELECT x FROM n';
    FRec.Add('index exit 0', TT3.Go(Fx, ['index', '--project', Fx.P('SqlCap.dpr'), '--db', Fx.Db]).ExitCode = 0);
    var R1: TSqlRun:= TT4b.RunSql(Fx, Fx.Db, ['--query', Cte1226, '--json']);
    FRec.Add('J1 JSON parses, exit 0 (non-empty answer)', R1.Parsed and (R1.Code = 0) and (R1.Rows > 0), 'exit=' + IntToStr(R1.Code));
    FRec.Add('J1 default prints 200 rows', R1.Rows = 200, 'rows=' + IntToStr(R1.Rows));  // dl:ok large-magic-number@97c0, magic-literal@97c0 -- REVIEWED 2026-12-06 DTEST4B: expected fixture number or literal copied from the runner check
    FRec.Add('J1 truncated=true', R1.Truncated);
    FRec.Add('J1 row_limit=200', R1.RowLimit = 200, 'row_limit=' + IntToStr(R1.RowLimit));  // dl:ok large-magic-number@dee7, magic-literal@dee7 -- REVIEWED 2026-12-06 DTEST4B: expected fixture number or literal copied from the runner check
    FRec.Add('J1 total_rows=1226', R1.Total = 1226, 'total_rows=' + IntToStr(R1.Total));  // dl:ok large-magic-number@1865, magic-literal@1865 -- REVIEWED 2026-12-06 DTEST4B: expected fixture number or literal copied from the runner check
    FRec.Add('J1 stderr NOTE names the cap and the total', TT4b.Rx(R1.Err, 'NOTE') and TT4b.Rx(R1.Err, '1226') and TT4b.Rx(R1.Err, '--limit'), R1.Err.Trim);
    var R2: TSqlRun:= TT4b.RunSql(Fx, Fx.Db, ['--query', Cte1226, '--json', '--limit', '0']);
    FRec.Add('J2 --limit 0 prints all 1226 rows', R2.Rows = 1226, 'rows=' + IntToStr(R2.Rows));  // dl:ok large-magic-number@a9f3, magic-literal@a9f3 -- REVIEWED 2026-12-06 DTEST4B: expected fixture number or literal copied from the runner check
    FRec.Add('J2 truncated=false, total_rows=1226', R2.Parsed and not R2.Truncated and (R2.Total = 1226));  // dl:ok large-magic-number@0dcb, magic-literal@0dcb -- REVIEWED 2026-12-06 DTEST4B: expected fixture number or literal copied from the runner check
    FRec.Add('J2 no NOTE on stderr', not TT4b.Rx(R2.Err, 'NOTE'), R2.Err.Trim);
    var R3: TSqlRun:= TT4b.RunSql(Fx, Fx.Db, ['--query', Cte150, '--json']);
    FRec.Add('J3 control: 150 rows, truncated=false', (R3.Rows = 150) and R3.Parsed and not R3.Truncated);  // dl:ok large-magic-number@1f41, magic-literal@1f41 -- REVIEWED 2026-12-06 DTEST4B: expected fixture number or literal copied from the runner check
    FRec.Add('J3 control: total_rows=150', R3.Total = 150, 'total_rows=' + IntToStr(R3.Total));  // dl:ok large-magic-number@e3d8, magic-literal@e3d8 -- REVIEWED 2026-12-06 DTEST4B: expected fixture number or literal copied from the runner check
    FRec.Add('J3 control: no NOTE on stderr', not TT4b.Rx(R3.Err, 'NOTE'), R3.Err.Trim);
    var R4: TSqlRun:= TT4b.RunSql(Fx, Fx.Db, ['--query', Cte1226, '--limit', '10']);
    FRec.Add('J4 text footer names the cap and the total', TT4b.Rx(R4.Txt, 'ROW CAP REACHED at 10 rows') and TT4b.Rx(R4.Txt, '1226'), R4.Txt.Trim);
    var R5: TSqlRun:= TT4b.RunSql(Fx, Fx.Db, ['--query', Cte1226, '--json', '--output', Fx.P('j5.json')]);
    var F5: TSqlRun:= TT4b.ParseSql(Fx.Text('j5.json'));
    FRec.Add('J5 --output without --limit writes all 1226 rows', F5.Parsed and (F5.Rows = 1226) and not F5.Truncated, 'rows=' + IntToStr(F5.Rows) + ' exit=' + IntToStr(R5.Code));  // dl:ok large-magic-number@b57b, magic-literal@b57b -- REVIEWED 2026-12-06 DTEST4B: expected fixture number or literal copied from the runner check
    FRec.Add('J5 no NOTE on stderr', not TT4b.Rx(R5.Err, 'NOTE'), R5.Err.Trim);
    var R6: TSqlRun:= TT4b.RunSql(Fx, Fx.Db, ['--query', Cte1226, '--json', '--output', Fx.P('j6.json'), '--limit', '10']);
    var F6: TSqlRun:= TT4b.ParseSql(Fx.Text('j6.json'));
    FRec.Add('J6 control: --output --limit 10 writes 10 rows, truncated, total 1226', F6.Parsed and (F6.Rows = 10) and F6.Truncated and (F6.Total = 1226), 'rows=' + IntToStr(F6.Rows));  // dl:ok large-magic-number@bec3, magic-literal@bec3 -- REVIEWED 2026-12-06 DTEST4B: expected fixture number or literal copied from the runner check
    FRec.Add('J6 control: and says so on stderr', TT4b.Rx(R6.Err, 'NOTE') and TT4b.Rx(R6.Err, '1226'), R6.Err.Trim);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs3SqlJsonCapReportedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs3SqlJsonCapReportedTest.T1SqlJsonCapReportedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SqlJsonCapReportedCheck', ['index exit 0',
    'J1 JSON parses, exit 0 (non-empty answer)',
    'J1 default prints 200 rows',
    'J1 truncated=true',
    'J1 row_limit=200',
    'J1 total_rows=1226',
    'J1 stderr NOTE names the cap and the total',
    'J2 --limit 0 prints all 1226 rows',
    'J2 truncated=false, total_rows=1226',
    'J2 no NOTE on stderr',
    'J3 control: 150 rows, truncated=false',
    'J3 control: total_rows=150',
    'J3 control: no NOTE on stderr',
    'J4 text footer names the cap and the total',
    'J5 --output without --limit writes all 1226 rows',
    'J5 no NOTE on stderr',
    'J6 control: --output --limit 10 writes 10 rows, truncated, total 1226',
    'J6 control: and says so on stderr']);
  TDUnitX.RegisterTestFixture(TDLT4bs3SqlJsonCapReportedTest);

end.