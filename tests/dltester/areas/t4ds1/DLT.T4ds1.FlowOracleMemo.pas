unit DLT.T4ds1.FlowOracleMemo;

/// <summary>Twin of run_flow_oracle_memo.ps1: the five flow oracles are memoised on the STORE (answers cross files: misses do not grow with the number of caller units), the DRAGLINT_VERIFY_ORACLE self-check finds no mismatch and is SEEN to fail under the =break fault mode, and the memo moved no finding.</summary>
/// <remarks>All 21 checks (1:1). Lib fixture flow_oracle_memo.1.txt; the caller unit is stamped out under A/B/C as the runner does. DRAGLINT_PROFILE / DRAGLINT_VERIFY_ORACLE are set in this process around each spawned lint-all only (TDLProcess inherits them) and cleared in a finally. Every engine call is a spawned engine (TT3.Go) in a scratch folder. Category t4ds1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_flow_oracle_memo.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds1')]
  TDLT4ds1FlowOracleMemoTest = class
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
    procedure T1FlowOracleMemoCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds1.Common;

type
  TOracleRow = record
    Found: Boolean;
    Calls: Integer;
    Misses: Integer;
  end;

const
  ORACLES: array[0..4] of string = ('owns', 'param-mode', 'record-def', 'managed-type', 'record-type');

/// <summary>The caller unit text stamped out under one suffix.</summary>
function CallerUnit(const pSuffix: string): string;
begin
  Result:= 'unit uCaller' + pSuffix + ';'#10'interface'#10'procedure Run' + pSuffix + ';'#10'implementation'#10'uses'#10'  uOracleLib;'#10 +
    'procedure Run' + pSuffix + ';'#10'var'#10'  S: TStat;'#10'  N: Integer;'#10'  T: TThing;'#10'  Msg: string;'#10'begin'#10'  S.Reset;'#10'  if S.Total > 0 then'#10'    Exit;'#10 +
    '  FetchValue(N);'#10'  if N > 0 then'#10'    Exit;'#10'  T := TThing.Create;'#10'  Inspect(T);'#10'  if Msg <> '''' then'#10'    Exit;'#10'end;'#10'end.'#10;
end;

/// <summary>Runs lint-all with the oracle environment set for this call only.</summary>
function RunLint(pFx: TC4Fx; const pDb, pVerify: string; pProfile: Boolean; out pExit: Integer): string;  // dl:ok boolean-flag-parameter@c658 -- REVIEWED 2026-12-06 DTEST4D: helper mirrors the runner function signature; the flag selects one of two fixed arms of the same query
begin
  SetEnvironmentVariable('DRAGLINT_VERIFY_ORACLE', nil);
  SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  if pVerify <> '' then
    SetEnvironmentVariable('DRAGLINT_VERIFY_ORACLE', PChar(pVerify));
  if pProfile then
    SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
  try
    var R: TDLProcResult:= TT3.Go(pFx, ['lint-all', '--db', pDb, '--rules-dir', TDLPaths.Repo('rules')]);
    pExit:= R.ExitCode;
    Result:= R.Both;
  finally
    SetEnvironmentVariable('DRAGLINT_VERIFY_ORACLE', nil);
    SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
  end;
end;

/// <summary>The profile row of one oracle ("oracle NAME  s (n call(s), m miss(es)").</summary>
function OracleRow(const pText, pName: string): TOracleRow;
begin
  Result.Found:= False;
  Result.Calls:= 0;
  Result.Misses:= 0;
  var M: TMatch:= TRegEx.Match(pText, 'oracle\s+' + TRegEx.Escape(pName) + '\s+([0-9.]+)\s*s\s+\((\d+)\s*call\(s\),\s*(\d+)\s*miss\(es\)');
  if M.Success then
  begin
    Result.Found:= True;
    Result.Calls:= StrToInt(M.Groups[2].Value);
    Result.Misses:= StrToInt(M.Groups[3].Value);
  end;
end;

/// <summary>The sorted finding lines of an output, joined (the runner's FindingKeys).</summary>
function FindingKeys(const pText: string): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var S: string in pText.Split([#10]) do
      if TRegEx.IsMatch(S, ':\d+:\d+\s+\[(error|warning|info|hint)\]') then
        L.Add(S.Trim);
    L.Sort;
    Result:= string.Join(#10, L.ToArray);
  finally
    L.Free;
  end;
end;

procedure TDLT4ds1FlowOracleMemoTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1oraclememo');
  try
    var Lib: string:= TT4.Fix('flow\flow_oracle_memo.1.txt');
    Fx.Put('one\uOracleLib.pas', Lib);
    Fx.Put('one\uCallerA.pas', CallerUnit('A'));
    Fx.Put('three\uOracleLib.pas', Lib);
    for var S: string in ['A', 'B', 'C'] do
      Fx.Put('three\uCaller' + S + '.pas', CallerUnit(S));
    var DbOne: string:= Fx.P('one.sqlite');
    var DbThree: string:= Fx.P('three.sqlite');
    TT3.Go(Fx, ['index', Fx.P('one'), '--db', DbOne]);
    TT3.Go(Fx, ['index', Fx.P('three'), '--db', DbThree]);
    FRec.Add('both fixture indexes built', TFile.Exists(DbOne) and TFile.Exists(DbThree));
    var X: Integer;
    var ProfOne: string:= RunLint(Fx, DbOne, '', True, X);
    var ProfThree: string:= RunLint(Fx, DbThree, '', True, X);
    var Plain: string:= RunLint(Fx, DbThree, '', False, X);
    var XVer: Integer;
    var Verified: string:= RunLint(Fx, DbThree, '1', False, XVer);
    var Broken: string:= RunLint(Fx, DbThree, 'break', False, X);

    for var O: string in ORACLES do
    begin
      var R: TOracleRow:= OracleRow(ProfThree, O);
      FRec.Add('V1 oracle ''' + O + ''' reported with calls > 0', R.Found and (R.Calls > 0),
        (if not R.Found then 'no ''oracle ' + O + ''' line under DRAGLINT_PROFILE' else 'calls=' + IntToStr(R.Calls)));
    end;
    for var O: string in ['owns', 'param-mode'] do
    begin
      var R1: TOracleRow:= OracleRow(ProfOne, O);
      var R3: TOracleRow:= OracleRow(ProfThree, O);
      if not (R1.Found and R3.Found) then
      begin
        FRec.Add('V2 ''' + O + ''' rows present in both runs', False, 'cannot compare -- a profile row is missing');
        Continue;
      end;
      FRec.Add('V2 ''' + O + ''' misses do NOT grow with the number of caller units', R3.Misses <= R1.Misses,
        '3-unit misses ' + IntToStr(R3.Misses) + ' vs 1-unit ' + IntToStr(R1.Misses));
      FRec.Add('V2 ''' + O + ''' is nowhere near the per-file 3x', R3.Misses < Max(2, R1.Misses * 2),
        '3-unit misses ' + IntToStr(R3.Misses) + ' vs 1-unit ' + IntToStr(R1.Misses));
    end;
    FRec.Add('V3 no mismatch under DRAGLINT_VERIFY_ORACLE=1', not Verified.Contains('EFlowOracleMismatch'));
    FRec.Add('V3 the verified run still exits cleanly', XVer <= 1, 'exit ' + IntToStr(XVer) + ' under the self-check');
    FRec.Add('V4 CONTROL an injected fault IS caught (DRAGLINT_VERIFY_ORACLE=break)', Broken.Contains('EFlowOracleMismatch'));
    FRec.Add('V4 CONTROL the fault mode is not the default (plain run is clean)', not Plain.Contains('EFlowOracleMismatch'));
    for var Arm: Integer:= 0 to 1 do
    begin
      var N: string:= (if Arm = 0 then 'plain' else 'verify=1');
      var T: string:= (if Arm = 0 then Plain else Verified);
      FRec.Add('V5 [' + N + '] record method call DEFINES the record (no used-before-assignment on S)', not TRegEx.IsMatch(T, 'used-before-assignment.*\bS\b'));
      FRec.Add('V5 [' + N + '] var parameter DEFINES the argument (no used-before-assignment on N)', not TRegEx.IsMatch(T, 'used-before-assignment.*\bN\b'));
      FRec.Add('V5 [' + N + '] non-owning callee lets the leak surface (object-leak PRESENT)', T.Contains('object-leak'));
    end;
    FRec.Add('V5 findings are IDENTICAL with and without the self-check', FindingKeys(Plain) = FindingKeys(Verified));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds1FlowOracleMemoTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1FlowOracleMemoTest.T1FlowOracleMemoCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>Every check id in the order the runner prints them.</summary>
function AllIds: TArray<string>;
begin
  Result:= ['both fixture indexes built'];
  for var O: string in ORACLES do
    Result:= Result + ['V1 oracle ''' + O + ''' reported with calls > 0'];
  for var O: string in ['owns', 'param-mode'] do
    Result:= Result + ['V2 ''' + O + ''' misses do NOT grow with the number of caller units', 'V2 ''' + O + ''' is nowhere near the per-file 3x'];
  Result:= Result + ['V3 no mismatch under DRAGLINT_VERIFY_ORACLE=1', 'V3 the verified run still exits cleanly',
    'V4 CONTROL an injected fault IS caught (DRAGLINT_VERIFY_ORACLE=break)', 'V4 CONTROL the fault mode is not the default (plain run is clean)'];
  for var N: string in ['plain', 'verify=1'] do
    Result:= Result + ['V5 [' + N + '] record method call DEFINES the record (no used-before-assignment on S)',
      'V5 [' + N + '] var parameter DEFINES the argument (no used-before-assignment on N)',
      'V5 [' + N + '] non-owning callee lets the leak surface (object-leak PRESENT)'];
  Result:= Result + ['V5 findings are IDENTICAL with and without the self-check'];
end;

initialization
  TC4Registry.Add('T1FlowOracleMemoCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4ds1FlowOracleMemoTest);

end.
