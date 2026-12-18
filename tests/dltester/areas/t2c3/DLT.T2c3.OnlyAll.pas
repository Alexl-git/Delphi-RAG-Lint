unit DLT.T2c3.OnlyAll;

/// <summary>`convert-apply --only` contract (C13, N3 and N4): names match case-insensitively, an
/// unknown name is ignored and reported in only_matched[] / only_unmatched[] (always present), the
/// text mode prints one ignored-names line, and with --only a #unuse that would strand only the
/// left-out instances is skipped (uses[] action skipped + a warning), advertised by capability
/// only_skips_unit_rules.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_only.ps1 (12 checks -> 12 tests, same
/// expectations; fixtures are the repo's tests\autotest\fixtures\unitrules, copied flat; the unit is
/// named OnlyAll because 'Only' may clash). Category t2c3.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>run_convert_apply_only.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3OnlyAllTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexed: Boolean;
    FCode: array[0..9] of Integer;
    FOut: array[0..9] of string;
    FJ: array[0..9] of TJSONValue;
    FInfo: TJSONValue;
    FText: string;
    function P(const pName: string): string;
    procedure Apply(pIdx: Integer; const pRules: string; const pExtra: array of string);
    class function Arr(pRoot: TJSONValue; const pPath: string): string;
    class function UsesCount(pRoot: TJSONValue; const pAction, pUnit, pRule, pReason: string): Integer;
  public
    /// <summary>Copies the unitrules fixture, indexes it and runs every scenario once, in the runner's order.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the parsed reports and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>N3a: --only btnOne: one converted, only_matched = [btnOne], only_unmatched = [].</summary>
    [Test] procedure N3a_OnlyBtnOne;
    /// <summary>N3b: --only btnOne,Nope: Nope is reported unmatched.</summary>
    [Test] procedure N3b_OnlyWithUnknown;
    /// <summary>N3c: --only BTNONE: case-insensitive, matched spelled as given.</summary>
    [Test] procedure N3c_CaseInsensitive;
    /// <summary>N3d: no --only: both keys present and empty, both instances converted.</summary>
    [Test] procedure N3d_NoOnlyKeysEmpty;
    /// <summary>N3e: text mode prints one ignored-names line, exit 0.</summary>
    [Test] procedure N3e_TextIgnoredLine;
    /// <summary>N3f: --only naming nothing: only_unmatched = [Nope], only_matched = [].</summary>
    [Test] procedure N3f_OnlyNamingNothing;
    /// <summary>N4a: info --json capabilities.only_skips_unit_rules is JSON true.</summary>
    [Test] procedure N4a_CapabilitySkipsUnitRules;
    /// <summary>N4e: control, no --only: both converted, the LibA removal planned, no skipped row.</summary>
    [Test] procedure N4e_ControlRemovalPlanned;
    /// <summary>N4b: --only btnOne --apply + #unuse LibA: btnOne converted, btnTwo and LibA left.</summary>
    [Test] procedure N4b_ApplyLeavesLibA;
    /// <summary>N4c: uses[] carries the skipped LibA row with its rule and reason.</summary>
    [Test] procedure N4c_UsesSkippedRow;
    /// <summary>N4d: and a "line 3: warning:" line in warnings[].</summary>
    [Test] procedure N4d_SkipWarning;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.T2c3.Common,
  DLT.WorkDir;

function TDLT2c3OnlyAllTest.P(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLT2c3OnlyAllTest.Apply(pIdx: Integer; const pRules: string; const pExtra: array of string);
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', P('R26Form.pas'), '--rules', P(pRules), '--db', FDb];
  for var E: string in pExtra do
    Args:= Args + [E];
  var R: TDLRunResult:= TCA.Run(Args, FWork);
  FCode[pIdx]:= R.ExitCode;
  FOut[pIdx]:= R.Both;
  FJ[pIdx].Free;
  FJ[pIdx]:= TCA.Json(R.Both);
end;

class function TDLT2c3OnlyAllTest.Arr(pRoot: TJSONValue; const pPath: string): string;
begin
  Result:= TCA.Join(TCA.Pluck(pRoot, pPath, ''), ',');
end;

class function TDLT2c3OnlyAllTest.UsesCount(pRoot: TJSONValue; const pAction, pUnit, pRule, pReason: string): Integer;
begin
  Result:= 0;
  var V: TJSONValue:= TCA.Node(pRoot, 'uses');
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if SameText(TCA.Str(E, 'action'), pAction) and ((pUnit = '') or SameText(TCA.Str(E, 'unit'), pUnit)) and  // dl:ok boolean-expression-complexity@b894 -- REVIEWED 2026-12-18 TESTCONVAD: one-shot compound assertion over independent result fields; splitting would hide the failure message
        ((pRule = '') or SameText(TCA.Str(E, 'rule'), pRule)) and ((pReason = '') or SameText(TCA.Str(E, 'reason'), pReason)) then
        Inc(Result);
end;

procedure TDLT2c3OnlyAllTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-onlyall');
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\autotest\fixtures\unitrules')) do
    TDLWorkDir.CopyInto(F, FWork);
  FDb:= P('fx.sqlite');
  TCA.Index(FWork, FDb, FWork);
  FIndexed:= TFile.Exists(FDb);
  Apply(0, 'r26convert.rules', ['--only', 'btnOne', '--format', 'json']);
  Apply(1, 'r26convert.rules', ['--only', 'btnOne,Nope', '--format', 'json']);
  Apply(2, 'r26convert.rules', ['--only', 'BTNONE', '--format', 'json']);
  Apply(3, 'r26convert.rules', ['--format', 'json']);
  Apply(4, 'r26convert.rules', ['--only', 'btnOne,Nope,Zip']);
  Apply(5, 'r26convert.rules', ['--only', 'Nope', '--format', 'json']);
  FInfo:= TCA.Json(TCA.Run(['info', '--json'], FWork).Both);
  Apply(6, 'r26unuse.rules', ['--format', 'json']);
  Apply(7, 'r26unuse.rules', ['--only', 'btnOne', '--apply', '--no-backup', '--format', 'json']);
  FText:= TCA.Text(P('R26Form.pas'));
end;

procedure TDLT2c3OnlyAllTest.TearDownFixture;
begin
  for var J: TJSONValue in FJ do
    J.Free;
  FInfo.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3OnlyAllTest.V_IndexBuilt;
begin
  Assert.IsTrue(FIndexed, 'the fixture index was built');
end;

procedure TDLT2c3OnlyAllTest.N3a_OnlyBtnOne;
begin
  Assert.IsTrue((FCode[0] = 0) and (FJ[0] <> nil) and (TCA.Count(FJ[0], 'converted') = 1) and SameText(Arr(FJ[0], 'only_matched'), 'btnOne') and  // dl:ok boolean-expression-complexity@bcc7 -- REVIEWED 2026-12-18 TESTCONVAD: one-shot compound assertion over independent result fields; splitting would hide the failure message
    (TCA.Node(FJ[0], 'only_unmatched') <> nil) and (TCA.Count(FJ[0], 'only_unmatched') = 0), FOut[0]);
end;

procedure TDLT2c3OnlyAllTest.N3b_OnlyWithUnknown;
begin
  Assert.IsTrue((FCode[1] = 0) and (FJ[1] <> nil) and (TCA.Str(FJ[1], 'ok') = 'true') and (TCA.Count(FJ[1], 'converted') = 1) and  // dl:ok boolean-expression-complexity@5bae -- REVIEWED 2026-12-18 TESTCONVAD: one-shot compound assertion over independent result fields; splitting would hide the failure message
    SameText(Arr(FJ[1], 'only_matched'), 'btnOne') and SameText(Arr(FJ[1], 'only_unmatched'), 'Nope'), FOut[1]);
end;

procedure TDLT2c3OnlyAllTest.N3c_CaseInsensitive;
begin
  Assert.IsTrue((FCode[2] = 0) and (FJ[2] <> nil) and (TCA.Count(FJ[2], 'converted') = 1) and TCA.Rx(TCA.Str(FJ[2], 'converted[0]'), 'btnOne') and
    SameText(Arr(FJ[2], 'only_matched'), 'BTNONE'), FOut[2]);
end;

procedure TDLT2c3OnlyAllTest.N3d_NoOnlyKeysEmpty;
begin
  Assert.IsTrue((FCode[3] = 0) and (FJ[3] <> nil) and (TCA.Node(FJ[3], 'only_matched') <> nil) and (TCA.Count(FJ[3], 'only_matched') = 0) and  // dl:ok boolean-expression-complexity@ede5 -- REVIEWED 2026-12-18 TESTCONVAD: one-shot compound assertion over independent result fields; splitting would hide the failure message
    (TCA.Count(FJ[3], 'only_unmatched') = 0) and (TCA.Count(FJ[3], 'converted') = 2), FOut[3]);
end;

procedure TDLT2c3OnlyAllTest.N3e_TextIgnoredLine;
begin
  Assert.IsTrue((FCode[4] = 0) and TRegEx.IsMatch(FOut[4], '^--only: no #convert instance named Nope, Zip \(ignored\)\r?$', [roIgnoreCase, roMultiLine]), FOut[4]);
end;

procedure TDLT2c3OnlyAllTest.N3f_OnlyNamingNothing;
begin
  Assert.IsTrue((FJ[5] <> nil) and (TCA.Count(FJ[5], 'only_matched') = 0) and SameText(Arr(FJ[5], 'only_unmatched'), 'Nope'), FOut[5]);
end;

procedure TDLT2c3OnlyAllTest.N4a_CapabilitySkipsUnitRules;
begin
  Assert.IsTrue((FInfo <> nil) and (TCA.Node(FInfo, 'capabilities.only_skips_unit_rules') is TJSONTrue), 'capabilities.only_skips_unit_rules is JSON true');
end;

procedure TDLT2c3OnlyAllTest.N4e_ControlRemovalPlanned;
begin
  Assert.IsTrue((FCode[6] = 0) and (FJ[6] <> nil) and (TCA.Count(FJ[6], 'converted') = 2) and (TCA.Str(FJ[6], 'uses_removed') = '1') and  // dl:ok boolean-expression-complexity@cec3 -- REVIEWED 2026-12-18 TESTCONVAD: one-shot compound assertion over independent result fields; splitting would hide the failure message
    (UsesCount(FJ[6], 'remove', 'LibA', '', '') = 1) and (UsesCount(FJ[6], 'skipped', '', '', '') = 0), FOut[6]);
end;

procedure TDLT2c3OnlyAllTest.N4b_ApplyLeavesLibA;
begin
  Assert.IsTrue((FCode[7] = 0) and TCA.Rx(FText, 'btnOne: TDstBtn;') and TCA.Rx(FText, 'btnTwo: TSrcBtn;') and
    TCA.Rx(FText, '\bLibA\b') and TCA.Rx(FText, '\bLibB\b'), FOut[7] + #10 + FText);
end;

procedure TDLT2c3OnlyAllTest.N4c_UsesSkippedRow;
begin
  Assert.IsTrue((FJ[7] <> nil) and (UsesCount(FJ[7], 'skipped', 'LibA', '#unuse LibA', 'would leave 1 unconverted instance(s) of TSrcBtn') = 1), FOut[7]);
end;

procedure TDLT2c3OnlyAllTest.N4d_SkipWarning;
begin
  var N: Integer:= 0;
  for var S: string in TCA.Pluck(FJ[7], 'warnings', '') do
    if TCA.Rx(S, '^line 3: warning: #unuse LibA skipped') then
      Inc(N);
  Assert.IsTrue((FJ[7] <> nil) and (N = 1), FOut[7]);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3OnlyAllTest);

end.
