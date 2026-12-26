unit DLT.T4fs17.UsageLogContractGuard;

/// <summary>Twin of run_usage_log_contract_guard.ps1 (U1): the usage log has ONE row contract (ts, what, units, avoided, tool grep|read|mcp, used, est_method; 7 TSV fields) and the report reads it. (1) the report over the LIVE stats log has no numeric / 'report' tool key (the 2026-09-29 shifted rows are repaired on read) and classifies every skipped row; (2) over a synthetic shifted fixture it repairs exactly one row and keeps tool 'report' (positive control); (3) the append helper lands a good row as 7 fields on one line with tabs / newlines sanitised, refuses a numeric tool and a ~N number with exit 2, and a refused call writes nothing.</summary>
/// <remarks>Twin of run_usage_log_contract_guard.ps1. 7 checks as the runner (1:1), plus the runner's SKIP (exit 77) when no usage log exists on this box (the worktree log, else the main checkout's through git's common dir, read-only). It runs the real tools\draglint-usage-report.cjs and tools\draglint-usage-append.cjs with node (until 2.9 it checked a Delphi port of them, so a change to the scripts was not seen); node missing is a failure. Scratch files live under the DLT scratch root. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_usage_log_contract_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17UsageLogContractGuardTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S17UsageLogCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit;

const
  IdNoNumeric = 'live log: no numeric tool key (shifted rows repaired)';
  IdClassified = 'live log: all skipped rows classified';
  IdFixture = 'fixture: shifted report row repaired in memory';
  IdGood = 'append: good row = 7 fields, one line, tabs/newlines sanitised';
  IdNumTool = 'append: numeric tool refused (exit 2)';
  IdTilde = 'append: ~N number refused (exit 2)';
  IdNothing = 'append: refused calls wrote nothing';
  RefusedExit = 2;
  RowFields = 7;
  ReportScript = 'tools\draglint-usage-report.cjs';
  AppendScript = 'tools\draglint-usage-append.cjs';

type
  /// <summary>The numbers the runner reads out of `draglint-usage-report.cjs --json`.</summary>
  TReport = record
    Skipped: Integer;
    SkippedClassified: Integer;
    Repaired: Integer;
    ByTool: TArray<string>;
    Text: string;
  end;

/// <summary>Runs one of the two node scripts.</summary>
function Node(const pScript: string; const pArgs: array of string; const pWork: string): TDLProcResult;
begin
  var Exe: string:= FileSearch('node.exe', GetEnvironmentVariable('PATH'));
  if Exe = '' then
    raise ETwinKitTool.Create('node is not on PATH (a missing tool is a failure, not a skip)');
  var A: TArray<string>:= [TDLPaths.Repo(pScript)];
  for var S: string in pArgs do
    A:= A + [S];
  Result:= TDLProcess.Run(Exe, A, pWork);
end;

/// <summary>The report of the real script over one log; every number is -1 when it printed no JSON.</summary>
function ReportOf(const pLog, pWork: string): TReport;
begin
  var R: TDLProcResult:= Node(ReportScript, ['--log', pLog, '--json'], pWork);
  Result.Skipped:= -1;
  Result.SkippedClassified:= -1;
  Result.Repaired:= -1;
  Result.ByTool:= nil;
  Result.Text:= R.Both;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
  try
    if J is not TJSONObject then
      Exit;
    Result.Skipped:= J.GetValue<Integer>('skipped');
    Result.Repaired:= J.GetValue<Integer>('repaired');
    Result.SkippedClassified:= 0;
    for var P: TJSONPair in J.GetValue<TJSONObject>('skippedByClass') do
      Inc(Result.SkippedClassified, StrToInt(P.JsonValue.Value));
    for var P: TJSONPair in J.GetValue<TJSONObject>('byTool') do
      Result.ByTool:= Result.ByTool + [P.JsonString.Value];
  finally
    J.Free;
  end;
end;
/// <summary>The rows of a log; none when it was not written.</summary>
function RowsOf(const pLog: string): TArray<string>;
begin
  Result:= if TFile.Exists(pLog) then TFile.ReadAllLines(pLog) else nil;
end;

/// <summary>The usage log the runner reads: the worktree's stats log, else the main checkout's found through git's common dir; '' when neither exists.</summary>
function LiveLog: string;
begin
  Result:= TDLPaths.Repo('stats\draglint-usage.log');
  if TFile.Exists(Result) then
    Exit;
  try
    var Common: string:= TTwinKit.Tool(TDLPaths.RepoRoot, 'git', ['rev-parse', '--path-format=absolute', '--git-common-dir']);
    var Main: string:= TPath.Combine(TPath.GetDirectoryName(Common.Replace('/', '\')), 'stats\draglint-usage.log');
    if (Common <> '') and TFile.Exists(Main) then
      Exit(Main);
  except  // dl:ok try-except-swallowed@70b9 -- REVIEWED 2026-12-09 DTEST4F: the runner ignores a failing git too: no common dir means no fallback log means the runner SKIP
    on ETwinKitTool do ;  // dl:ok empty-except@7e01 -- REVIEWED 2026-12-09 DTEST4F: the runner ignores a failing git too (no common dir = no fallback log = the runner's SKIP)  // dl:ok empty-on-handler@3b16 -- REVIEWED 2026-12-09 DTEST4F: the runner ignores a failing git too: no common dir means no fallback log means the runner SKIP
  end;
  Result:= '';
end;

procedure TDLT4fs17UsageLogContractGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-usagelog');
  try
    // 1. live log
    var Log: string:= LiveLog;
    if Log = '' then
    begin
      FSkip:= 'SKIP live log missing and no main-checkout log (the runner exits 77)';
      Exit;
    end;
    var J: TReport:= ReportOf(Log, Fx.Work);
    var Bad: string:= '';
    for var T: string in J.ByTool do
      if TRegEx.IsMatch(T, '^\d+$') then
        Bad:= Bad + (if Bad = '' then '' else ',') + T;
    FRec.Add(IdNoNumeric, (Bad = '') and (J.ByTool <> nil), 'found: ' + Bad + (if J.ByTool = nil then J.Text else ''));
    FRec.Add(IdClassified, (J.Skipped >= 0) and (J.SkippedClassified = J.Skipped), 'skipped=' + IntToStr(J.Skipped) + ' classified=' + IntToStr(J.SkippedClassified));

    // 2. synthetic shifted row (positive control)
    var Fixture: string:= Fx.P('fx.log');
    var FixtureCols: TArray<string>:= ['2026-09-29T04:00:09Z', 'report', 'x round-trip', '2', '4000', 'report', '900'];
    var FixtureRow: string:= string.Join(#9, FixtureCols);
    TFile.WriteAllText(Fixture, FixtureRow + #13#10, TEncoding.ASCII);
    var F: TReport:= ReportOf(Fixture, Fx.Work);
    var HasReport: Boolean:= False;
    for var T: string in F.ByTool do
      if T = 'report' then
        HasReport:= True;
    FRec.Add(IdFixture, (F.Repaired = 1) and (F.Skipped = 0) and HasReport, 'repaired=' + IntToStr(F.Repaired) + ' skipped=' + IntToStr(F.Skipped));

    // 3. append helper
    var Out3: string:= Fx.P('out.log');
    Node(AppendScript, ['--log', Out3, '--what', 'a'#9'b'#10'c', '--units', '2', '--avoided', '500', '--tool', 'grep', '--used', '40'], Fx.Work);
    var Lines: TArray<string>:= RowsOf(Out3);
    FRec.Add(IdGood, (Length(Lines) = 1) and (Length(Lines[0].Split([#9])) = RowFields) and Lines[0].EndsWith('cons-v1'), 'lines=' + IntToStr(Length(Lines)));
    var Code: Integer:= Node(AppendScript, ['--log', Out3, '--what', 'w', '--units', '2', '--avoided', '500', '--tool', '4000', '--used', '40'], Fx.Work).ExitCode;
    FRec.Add(IdNumTool, Code = RefusedExit, 'exit=' + IntToStr(Code));
    Code:= Node(AppendScript, ['--log', Out3, '--what', 'w', '--units', '~2', '--avoided', '500', '--tool', 'grep', '--used', '40'], Fx.Work).ExitCode;
    FRec.Add(IdTilde, Code = RefusedExit, 'exit=' + IntToStr(Code));
    FRec.Add(IdNothing, Length(RowsOf(Out3)) = 1, 'lines=' + IntToStr(Length(RowsOf(Out3))));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs17UsageLogContractGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17UsageLogContractGuardTest.T1S17UsageLogCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S17UsageLogCheck', [IdNoNumeric, IdClassified, IdFixture, IdGood, IdNumTool, IdTilde, IdNothing]);
  TDUnitX.RegisterTestFixture(TDLT4fs17UsageLogContractGuardTest);

end.
