unit DLT.V170t.OutputCaps;

/// <summary>Twin of run_output_caps.ps1 (Gitea #38): `outline --kind / --no-locals / --limit`, `usages --limit` and `query unit-usage --limit` cap the output of
/// one large unit. Every option is opt-in: without one the output is unchanged (C1, C6, C8); with one the row count is capped and a note says how many rows
/// matched (C4, C5, C9, C10), the totals of `usages --json --limit` still carry the full counts (C7), and `unit-usage` leaves a PROJECT FILE out of the
/// "N of M" count (GitHub #28).</summary>
/// <remarks>11 checks of the runner (SANITY + C1-C10) -> 11 tests, conditions as the runner's (-match case-insensitive as C4Rx, the stderr note of C5 / C10 read
/// from the stderr stream alone, JSON read from stdout alone). The fixture is the runner's: uLib.pas (tests\dltester\areas\v170btestconvt\fixtures\
/// ocp_src_uLib.pas.fix), three importer units generated in code and P.dpr listing all four. DRAGLINT_RULE_CACHE is 0 for the index run and restored.
/// Not thread-safe. Category v170btestconvt.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_output_caps.ps1 twin.</summary>
  [TestFixture]
  [Category('v170btestconvt')]
  TDLV170tOutputCapsTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FReads: Integer;
    procedure IndexFixture;
    procedure OutlineChecks(const pLib, pDb: string);
    procedure UsagesChecks(const pDb: string);
    procedure UnitUsageChecks(const pDb: string);
  public
    /// <summary>Indexes the fixture and records every check once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V170tCapsCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.Engine,
  DLT.TwinKit;

const
  ID_SANITY = 'SANITY: fixture indexed';
  ID_C1 = 'C1 outline (no option): local_var and param rows are still there';
  ID_C2 = 'C2 outline --no-locals: neither kind, the class and its method stay';
  ID_C3 = 'C3 outline --kind method: only method rows';
  ID_C4 = 'C4 outline --limit 2: two rows, then how many matched';
  ID_C5 = 'C5 outline --format json --limit 2: an array of two, the note on stderr';
  ID_C6 = 'C6 usages --json (no option): no "limit" / "totals" keys';
  ID_C7 = 'C7 usages --json --limit 1: each group at most one row, totals carry the full counts';
  ID_C8 = 'C8 query unit-usage (no option): every importer listed';
  ID_C9 = 'C9 query unit-usage --limit 1: one importer, a note, the summary still counts all';
  ID_C10 = 'C10 query unit-usage --json --limit 1: an array of one, the note on stderr';
  IMPORTERS = 3;   // uUser1..uUser3; P.dpr is the fourth importing file
  MIN_READS = 3;   // the runner's `$reads -ge 3`
  ROW_RX = '^[a-z_]+\s+\S+\s+\d+(\s|$)';
  USER_UNIT = 'unit uUser%0:d;'#13#10#13#10'interface'#13#10#13#10'procedure Run%0:d;'#13#10#13#10'implementation'#13#10#13#10'uses'#13#10'  uLib;'#13#10#13#10 +
    'procedure Run%0:d;'#13#10'begin'#13#10'  GBox.Put(GBox.V, %0:d);'#13#10'end;'#13#10#13#10'end.'#13#10;
  PROJECT_SRC = 'program P;'#13#10#13#10'uses'#13#10'  uLib, uUser1, uUser2, uUser3;'#13#10#13#10'begin'#13#10'end.'#13#10;

/// <summary>The number of outline-style rows of a text (kind, name and a line number per line).</summary>
function Rows(const pText: string): Integer;
begin
  Result:= 0;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, ROW_RX) then
      Inc(Result);
end;

/// <summary>Parses a JSON text, nil when it is not JSON.</summary>
function TryJson(const pText: string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pText);
end;

procedure TDLV170tOutputCapsTest.IndexFixture;
begin
  FFx.Put('src\uLib.pas', TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\v170btestconvt\fixtures\ocp_src_uLib.pas.fix'), TEncoding.ASCII));
  for var N: Integer:= 1 to IMPORTERS do
    FFx.Put(Format('src\uUser%d.pas', [N]), Format(USER_UNIT, [N]));
  FFx.Put('src\P.dpr', PROJECT_SRC);
  SetEnvironmentVariable('DRAGLINT_RULE_CACHE', '0');
  var Idx: TC4Res;
  try
    Idx:= FFx.Run(['index', '--project', FFx.P('src\P.dpr'), '--db', FFx.P('p.sqlite')]);
  finally
    SetEnvironmentVariable('DRAGLINT_RULE_CACHE', nil);
  end;
  FRec.Add(ID_SANITY, Idx.Code = 0, Idx.Out);
end;

procedure TDLV170tOutputCapsTest.OutlineChecks(const pLib, pDb: string);
begin
  var O1: string:= FFx.Run(['outline', '--file', pLib, '--db', pDb]).Out;
  FRec.Add(ID_C1, C4Rx(O1, '(?m)^local_var') and C4Rx(O1, '(?m)^param'), O1);
  var R2: TC4Res:= FFx.Run(['outline', '--file', pLib, '--db', pDb, '--no-locals']);
  FRec.Add(ID_C2, (R2.Code = 0) and not C4Rx(R2.Out, '(?m)^(local_var|param)\b') and C4Rx(R2.Out, 'uLib\.TBox\b') and C4Rx(R2.Out, 'uLib\.TBox\.Put'), R2.Out);
  var O3: string:= FFx.Run(['outline', '--file', pLib, '--db', pDb, '--kind', 'method']).Out;
  var All3: Integer:= 0;
  var Bad3: Integer:= 0;
  for var L: string in O3.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, ROW_RX) then
    begin
      Inc(All3);
      if not C4Rx(L, '^method\s') then
        Inc(Bad3);
    end;
  FRec.Add(ID_C3, (All3 >= 1) and (Bad3 = 0), O3);
  var All: Integer:= Rows(O1);
  var O4: string:= FFx.Run(['outline', '--file', pLib, '--db', pDb, '--limit', '2']).Out;
  FRec.Add(ID_C4, (Rows(O4) = 2) and C4Rx(O4, Format('first 2 of %d row\(s\)', [All])), O4);
  var R5: TDLRunResult:= TTwinKit.Eng(FFx, ['outline', '--file', pLib, '--db', pDb, '--format', 'json', '--limit', '2']);
  var J5: TJSONValue:= TryJson(R5.StdOut);
  try
    FRec.Add(ID_C5, (J5 is TJSONArray) and (TJSONArray(J5).Count = 2) and C4Rx(R5.StdErr, Format('first 2 of %d row\(s\)', [All])),
      'stdout: ' + R5.StdOut + ' | stderr: ' + R5.StdErr);
  finally
    J5.Free;
  end;
end;

procedure TDLV170tOutputCapsTest.UsagesChecks(const pDb: string);
begin
  var U6: TDLRunResult:= TTwinKit.Eng(FFx, ['usages', '--name', 'GBox', '--json', '--db', pDb]);
  var J6: TJSONValue:= TryJson(U6.StdOut);
  try
    if J6 is TJSONObject then
      FReads:= C4Len(J6, 'reads');
    FRec.Add(ID_C6, (J6 is TJSONObject) and (TJSONObject(J6).GetValue('limit') = nil) and (TJSONObject(J6).GetValue('totals') = nil) and (FReads >= MIN_READS),
      'reads: ' + IntToStr(FReads));
  finally
    J6.Free;
  end;
  var U7: TDLRunResult:= TTwinKit.Eng(FFx, ['usages', '--name', 'GBox', '--json', '--limit', '1', '--db', pDb]);
  var J7: TJSONValue:= TryJson(U7.StdOut);
  try
    var GroupsOk: Boolean:= J7 is TJSONObject;
    if GroupsOk then
      for var G: string in ['declarations', 'reads', 'writes', 'calls', 'types', 'attributes', 'events'] do
        if C4Len(J7, G) > 1 then
          GroupsOk:= False;
    var Totals: TJSONValue:= nil;
    if GroupsOk then
      Totals:= TJSONObject(J7).GetValue('totals');
    FRec.Add(ID_C7, GroupsOk and (C4Int(J7, 'limit') = 1) and (Totals <> nil) and (C4Int(Totals, 'reads') = FReads), U7.StdOut);
  finally
    J7.Free;
  end;
end;

procedure TDLV170tOutputCapsTest.UnitUsageChecks(const pDb: string);
begin
  var Users: Integer:= 0;
  var Q8: string:= FFx.Run(['query', 'unit-usage', '--unit', 'uLib', '--db', pDb]).Out;
  for var N: Integer:= 1 to IMPORTERS do
    if C4Rx(Q8, Format('uUser%d\.pas', [N])) then
      Inc(Users);
  FRec.Add(ID_C8, (Users = IMPORTERS) and C4Rx(Q8, '3 of 3 importing file\(s\) reference it; 1 project file') and C4Rx(Q8, 'P\.dpr\s+uses\(program\)\s+PROJECT FILE'), Q8);
  var Q9: string:= FFx.Run(['query', 'unit-usage', '--unit', 'uLib', '--db', pDb, '--limit', '1']).Out;
  var Imp9: Integer:= 0;
  for var L: string in Q9.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, '^\s+\S+\.(pas|dpr)\s+uses\(') then
      Inc(Imp9);
  FRec.Add(ID_C9, (Imp9 = 1) and C4Rx(Q9, 'first 1 of 4 importing file') and C4Rx(Q9, '3 of 3 importing file\(s\) reference it; 1 project file'), Q9);
  var Q10: TDLRunResult:= TTwinKit.Eng(FFx, ['query', 'unit-usage', '--unit', 'uLib', '--db', pDb, '--json', '--limit', '1']);
  var J10: TJSONValue:= TryJson(Q10.StdOut);
  try
    FRec.Add(ID_C10, (J10 is TJSONArray) and (TJSONArray(J10).Count = 1) and C4Rx(Q10.StdErr, 'first 1 of 4 importing file'),
      'stdout: ' + Q10.StdOut + ' | stderr: ' + Q10.StdErr);
  finally
    J10.Free;
  end;
end;

procedure TDLV170tOutputCapsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('v170t-caps');
  IndexFixture;
  var Db: string:= FFx.P('p.sqlite');
  OutlineChecks(FFx.P('src\uLib.pas'), Db);
  UsagesChecks(Db);
  UnitUsageChecks(Db);
end;

procedure TDLV170tOutputCapsTest.TearDownFixture;
begin
  FRec.Free;
  FFx.Free;
end;

procedure TDLV170tOutputCapsTest.T1V170tCapsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V170tCapsCheck', [ID_SANITY, ID_C1, ID_C2, ID_C3, ID_C4, ID_C5, ID_C6, ID_C7, ID_C8, ID_C9, ID_C10]);
  TDUnitX.RegisterTestFixture(TDLV170tOutputCapsTest);

end.
