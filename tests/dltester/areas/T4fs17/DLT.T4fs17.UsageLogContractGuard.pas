unit DLT.T4fs17.UsageLogContractGuard;

/// <summary>Twin of run_usage_log_contract_guard.ps1 (U1): the usage log has ONE row contract (ts, what, units, avoided, tool grep|read|mcp, used, est_method; 7 TSV fields) and the report reads it. (1) the report over the LIVE stats log has no numeric / 'report' tool key (the 2026-09-29 shifted rows are repaired on read) and classifies every skipped row; (2) over a synthetic shifted fixture it repairs exactly one row and keeps tool 'report' (positive control); (3) the append helper lands a good row as 7 fields on one line with tabs / newlines sanitised, refuses a numeric tool and a ~N number with exit 2, and a refused call writes nothing.</summary>
/// <remarks>Twin of run_usage_log_contract_guard.ps1. 7 checks as the runner (1:1), plus the runner's SKIP (exit 77) when no usage log exists on this box (the worktree log, else the main checkout's through git's common dir, read-only). The twin never starts node: tools\draglint-usage-report.cjs (row parsing, shift repair, tool / class tallies) and tools\draglint-usage-append.cjs (argument validation, sanitising, CRLF row) are ported to Delphi in this unit and asserted on the same inputs; a change to the .cjs files is NOT seen by this twin. Scratch files live under the DLT scratch root. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-09 DTEST4F: DUnitX is a library unit outside the scratch lint index, as in every other area unit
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
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  System.DateUtils,
  DLT.Paths,
  DLT.TwinKit;

const
  IdNoNumeric = 'live log: no numeric tool key (shifted rows repaired)';
  IdClassified = 'live log: all skipped rows classified';
  IdFixture = 'fixture: shifted report row repaired in memory';
  IdGood = 'append: good row = 7 fields, one line, tabs/newlines sanitised';
  IdNumTool = 'append: numeric tool refused (exit 2)';
  IdTilde = 'append: ~N number refused (exit 2)';
  IdNothing = 'append: refused calls wrote nothing';
  MinColumns = 3;
  MaxColumns = 7;
  RefusedExit = 2;

type
  /// <summary>The numbers the runner reads out of `draglint-usage-report.cjs --json`.</summary>
  TReport = record
    Skipped: Integer;
    SkippedClassified: Integer;
    Repaired: Integer;
    ByTool: TArray<string>;
  end;

/// <summary>Port of num(s) of the report: Number(String(s || '').replace(/[,_]/g, '')) when finite, else not a number.</summary>
function Num(const pText: string; out pValue: Double): Boolean;
begin
  var S: string:= TRegEx.Replace(pText, '[,_]', '').Trim;
  if S = '' then
  begin
    pValue:= 0;
    Exit(True);
  end;
  Result:= TRegEx.IsMatch(S, '^[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?$') and TryStrToFloat(S, pValue, TFormatSettings.Invariant);
end;

/// <summary>Port of classify(line, c) of the report: the class of a row the parser cannot use.</summary>
function Classify(const pLine: string; pColumns: Integer): string;
begin
  if TRegEx.IsMatch(pLine, '^usage\s', [roIgnoreCase]) then Exit('prefixed');
  if TRegEx.IsMatch(pLine.Substring(1), '\d{4}-\d{2}-\d{2}T\d{2}:') and TRegEx.IsMatch(pLine, '^\d{4}-') then Exit('concatenated');
  if not TRegEx.IsMatch(pLine, '^\d{4}-\d{2}') then Exit('split');
  if (pColumns = 4) or (pColumns = 3) then Exit('4-field');  // dl:ok magic-literal@4d26 -- REVIEWED 2026-12-09 DTEST4F: expected value or protocol literal copied from the runner check it twins
  if (pColumns > MaxColumns) or (pColumns < MinColumns) then Exit('column-count');
  Result:= 'non-numeric';
end;

/// <summary>Port of main() of draglint-usage-report.cjs, reduced to the fields the runner asserts.</summary>
function ReportOf(const pText: string): TReport;
begin
  Result.Skipped:= 0;
  Result.SkippedClassified:= 0;
  Result.Repaired:= 0;
  Result.ByTool:= nil;
  var Classes: TDictionary<string, Integer>:= TDictionary<string, Integer>.Create;
  var Tools: TList<string>:= TList<string>.Create;
  try
    for var Line: string in TRegEx.Split(pText, '\r?\n') do
    begin
      if (Line.Trim = '') or Line.StartsWith('#') then
        Continue;
      var C: TArray<string>:= Line.Split([#9]);
      if (Length(C) = 7) and (C[1] = 'report') and (C[5] = 'report') then  // dl:ok magic-literal@e058 -- REVIEWED 2026-12-09 DTEST4F: expected value or protocol literal copied from the runner check it twins
      begin
        C:= [C[0], C[2], C[3], C[4], C[5], C[6]];
        Inc(Result.Repaired);
      end;
      var Claimed: Double;
      var HasClaimed: Boolean:= (Length(C) >= 4) and (Length(C) <= MaxColumns) and Num(C[3], Claimed);  // dl:ok manual-inrange@97f9, magic-literal -- REVIEWED 2026-12-09 DTEST4F: literal port of the .cjs column-count test; REVIEWED 2026-12-09 DTEST4F: expected value or protocol literal copied from the runner check it twins
      if (not HasClaimed) or not TRegEx.IsMatch(C[0], '^\d{4}-\d{2}') then
      begin
        Inc(Result.Skipped);
        var K: string:= Classify(Line, Length(C));
        var N: Integer;
        Classes.TryGetValue(K, N);  // dl:ok ignored-must-use-result@a115 -- REVIEWED 2026-12-09 DTEST4F: port of the .cjs arg() helper: a missing optional argument is handled by the empty default
        Classes.AddOrSetValue(K, N + 1);
        Continue;
      end;
      var Tool: string:= (if Length(C) > 4 then C[4].Trim.ToLower else '');  // dl:ok magic-literal@3d70 -- REVIEWED 2026-12-09 DTEST4F: expected value or protocol literal copied from the runner check it twins
      if Tool = '' then
        Tool:= 'unspecified';
      if not Tools.Contains(Tool) then
        Tools.Add(Tool);
    end;
    for var V: Integer in Classes.Values do
      Inc(Result.SkippedClassified, V);
    Result.ByTool:= Tools.ToArray;
  finally
    Tools.Free;
    Classes.Free;
  end;
end;

/// <summary>Port of arg(argv, name) of the append helper: the value after the first occurrence of name.</summary>
function ArgOf(const pArgv: TArray<string>; const pName: string; out pValue: string): Boolean;
begin
  Result:= False;
  pValue:= '';
  for var I: Integer:= 0 to Length(pArgv) - 1 do
    if pArgv[I] = pName then
    begin
      if I + 1 < Length(pArgv) then
      begin
        pValue:= pArgv[I + 1];
        Result:= True;
      end;
      Exit;
    end;
end;

/// <summary>Port of main() of draglint-usage-append.cjs: validates, then appends one row; nothing is written when refused.</summary>
/// <returns>The process exit code (0 written, 2 refused).</returns>
function AppendOf(const pArgv: TArray<string>; const pDefaultLog: string): Integer;
begin
  var Log: string;
  if not ArgOf(pArgv, '--log', Log) or (Log = '') then
    Log:= pDefaultLog;
  var What, Tool, Method, V: string;
  ArgOf(pArgv, '--what', What);
  What:= TRegEx.Replace(What, '[\t\r\n]+', ' ').Trim;
  ArgOf(pArgv, '--tool', Tool);
  Tool:= Tool.Trim.ToLower;
  if not ArgOf(pArgv, '--method', Method) or (Method = '') then
    Method:= 'cons-v1';
  Method:= TRegEx.Replace(Method, '[\t\r\n\s]+', '');
  var Bad: Boolean:= False;
  var Nums: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    for var K: string in ['units', 'avoided', 'used'] do
      if not ArgOf(pArgv, '--' + K, V) or not TRegEx.IsMatch(V, '^\d+\z') then
        Bad:= True
      else
        Nums.Add(K, V);
    if What = '' then Bad:= True;
    if (Tool <> 'grep') and (Tool <> 'read') and (Tool <> 'mcp') then Bad:= True;
    if Method = '' then Bad:= True;
    if Bad then
      Exit(RefusedExit);
    var Ts: string:= FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Now));
    var Cols: TArray<string>:= [Ts, What, Nums['units'], Nums['avoided'], Tool, Nums['used'], Method];
    var Row: string:= string.Join(#9, Cols) + #13#10;
    TFile.AppendAllText(Log, Row, TEncoding.ASCII);
    Result:= 0;
  finally
    Nums.Free;
  end;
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
    var J: TReport:= ReportOf(TFile.ReadAllText(Log, TEncoding.UTF8));
    var Bad: string:= '';
    for var T: string in J.ByTool do
      if TRegEx.IsMatch(T, '^\d+$') then
        Bad:= Bad + (if Bad = '' then '' else ',') + T;
    FRec.Add(IdNoNumeric, Bad = '', 'found: ' + Bad);
    FRec.Add(IdClassified, J.SkippedClassified = J.Skipped, 'skipped=' + IntToStr(J.Skipped) + ' classified=' + IntToStr(J.SkippedClassified));

    // 2. synthetic shifted row (positive control)
    var Fixture: string:= Fx.P('fx.log');
    var FixtureCols: TArray<string>:= ['2026-09-29T04:00:09Z', 'report', 'x round-trip', '2', '4000', 'report', '900'];
    var FixtureRow: string:= string.Join(#9, FixtureCols);
    TFile.WriteAllText(Fixture, FixtureRow + #13#10, TEncoding.ASCII);
    var F: TReport:= ReportOf(TFile.ReadAllText(Fixture, TEncoding.UTF8));
    var HasReport: Boolean:= False;
    for var T: string in F.ByTool do
      if T = 'report' then
        HasReport:= True;
    FRec.Add(IdFixture, (F.Repaired = 1) and (F.Skipped = 0) and HasReport, 'repaired=' + IntToStr(F.Repaired) + ' skipped=' + IntToStr(F.Skipped));

    // 3. append helper
    var Out3: string:= Fx.P('out.log');
    AppendOf(['--log', Out3, '--what', 'a'#9'b'#10'c', '--units', '2', '--avoided', '500', '--tool', 'grep', '--used', '40'], Out3);
    var Lines: TArray<string>:= TFile.ReadAllLines(Out3);
    FRec.Add(IdGood, (Length(Lines) = 1) and (Length(Lines[0].Split([#9])) = 7) and Lines[0].EndsWith('cons-v1'), 'lines=' + IntToStr(Length(Lines)));  // dl:ok magic-literal@7401 -- REVIEWED 2026-12-09 DTEST4F: expected value or protocol literal copied from the runner check it twins
    var Code: Integer:= AppendOf(['--log', Out3, '--what', 'w', '--units', '2', '--avoided', '500', '--tool', '4000', '--used', '40'], Out3);
    FRec.Add(IdNumTool, Code = RefusedExit, 'exit=' + IntToStr(Code));
    Code:= AppendOf(['--log', Out3, '--what', 'w', '--units', '~2', '--avoided', '500', '--tool', 'grep', '--used', '40'], Out3);
    FRec.Add(IdTilde, Code = RefusedExit, 'exit=' + IntToStr(Code));
    FRec.Add(IdNothing, Length(TFile.ReadAllLines(Out3)) = 1);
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
