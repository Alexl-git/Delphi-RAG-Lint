unit DLT.T5as5.FixOldFixers;

/// <summary>Twin of tests\autofix\v151-FIX-OLD\run_v151_FIX-OLD_fixers.ps1: per case, the rule fires on FoUnit.pas, `lint --fix
/// --apply --compile-gate` writes exactly FoUnit.expected.pas through the engine's compile gate, the written project builds, and
/// after a reindex only the case's declined findings remain.</summary>
/// <remarks>9 cases x 5 checks = 45 tests (one per Check line, in the runner's order; the case list is the runner's glob
/// v151-FIX-OLD-* with a case.txt, pinned here and re-read at run time). COMPILES (S5 redesign 1): the engine's --compile-gate
/// builds run through T5S5.GatedEng and the "written project builds" msbuild through T5S5.MsBuild, both after the compiler gate
/// (HOLD files, 3-compiler machine cap, 30 min); every build lands in the TDLWorkDir copy of the case. Library DB (S5 redesign 2):
/// the two "library" cases get --library-db = the ONE scratch copy per DLTester process (DLT.T3s5b.Common TT3s5bLib.Path); when
/// the platform library is missing they pass as SKIP, as the runner skips them. DRAGLINT_RENAME_TEST_UNGATED=1 is set for the
/// children, as the runner sets it. Without RAD Studio every test passes as SKIP (the runner exits 0). Category t5as5.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX / FireDAC are not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.T2c4.Common;

type
  /// <summary>run_v151_FIX-OLD_fixers.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as5')]
  TDLT5as5FixOldFixersTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every case once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure FixOldCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T3s5b.Common,
  DLT.T5as5.Common;

const
  CASES: array[0..8] of string = ('dead-store-before-out-arg', 'grlf2-write-only-local', 'identifier-case-mismatch', 'is-always-true',
    'local-shadows-field', 'nested-with', 'repeated-else-if-condition', 'unused-global', 'with-statement');
  ENV_UNGATED = 'DRAGLINT_RENAME_TEST_UNGATED';
  TAIL = 1200;

function Ids(const pCase: string): TArray<string>;
begin
  var N: string:= 'v151-FIX-OLD-' + pCase;
  Result:= [N + ': rule fires before the fix', N + ': --fix --compile-gate exit 0', N + ': written bytes = FoUnit.expected.pas',
    N + ': the written project builds', N + ': findings left = case.txt line 2'];
end;

function CountFindings(const pDb, pUnit, pRule: string; const pExtra: TArray<string>; const pCwd: string): Integer;
begin
  var LintAll: Boolean:= False;
  for var E: string in pExtra do
    if E = 'lint-all' then
      LintAll:= True;
  var R: TDLProcResult;
  if LintAll then
    R:= T5S5.Eng(['lint-all', '--db', pDb, '--rule', pRule, '--json'], pCwd)
  else
  begin
    var A: TArray<string>:= ['lint', '--in', pUnit, '--db', pDb, '--rule', pRule, '--json'];
    R:= T5S5.Eng(A + pExtra, pCwd);
  end;
  var T: string:= R.StdOut.Trim;
  if not T.StartsWith('[') then
    Exit(-1);
  Result:= 0;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(T);
  try
    if V is TJSONArray then
      for var F: TJSONValue in TJSONArray(V) do
        if SameText(F.GetValue<string>('rule', ''), pRule) or SameText(F.GetValue<string>('rule_id', ''), pRule) or
          SameText(F.GetValue<string>('id', ''), pRule) then
          Inc(Result);
  finally
    V.Free;
  end;
end;

procedure RunCase(pRec: TC4Rec; const pTmp, pCase: string);
begin
  var Id: TArray<string>:= Ids(pCase);
  var CaseDir: string:= TDLPaths.Repo('tests\autofix\v151-FIX-OLD-' + pCase);
  var Spec: TArray<string>:= TFile.ReadAllLines(TPath.Combine(CaseDir, 'case.txt'));
  var Rule: string:= Spec[0].Trim;
  var Leave: Integer:= 0;
  if (Length(Spec) > 1) and (Spec[1].Trim <> '') then
    Leave:= StrToInt(Spec[1].Trim);
  var Extra: TArray<string>:= [];
  if (Length(Spec) > 2) and (Spec[2].Trim <> '') then
    Extra:= Spec[2].Trim.Split([' ']);
  var Lib: Boolean:= False;
  var Ex2: TArray<string>:= [];
  for var E: string in Extra do
    if E = 'library' then
      Lib:= True
    else
      Ex2:= Ex2 + [E];
  if Lib then
  begin
    if not TT3s5bLib.Available then
    begin
      for var S: string in Id do
        pRec.Add(S, True, 'SKIP: no platform library');
      Exit;
    end;
    Ex2:= Ex2 + ['--library-db', TT3s5bLib.Path];
  end;
  var D: string:= TPath.Combine(pTmp, 'v151-FIX-OLD-' + pCase);
  TDirectory.CreateDirectory(D);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\autofix\v151-FIX-OLD\template')) do
    TFile.Copy(F, TPath.Combine(D, TPath.GetFileName(F)), True);
  TFile.Copy(TPath.Combine(CaseDir, 'FoUnit.pas'), TPath.Combine(D, 'FoUnit.pas'), True);
  var UnitF: string:= TPath.Combine(D, 'FoUnit.pas');
  var Proj: string:= TPath.Combine(D, 'FoDemo.dproj');
  var Db: string:= TPath.Combine(D, 'p.sqlite');
  T5S5.Eng(['index', '--project', Proj, '--db', Db, '--library-db', 'none'], D);
  var Before: Integer:= CountFindings(Db, UnitF, Rule, Ex2, D);
  pRec.Add(Id[0], Before > Leave, Format('%d > %d', [Before, Leave]));
  var ViaLintAll: Boolean:= False;
  for var E: string in Ex2 do
    if E = 'lint-all' then
      ViaLintAll:= True;
  var FixArgs: TArray<string>;
  if ViaLintAll then  // dl:ok ifthen-to-if-expression@5b56 -- REVIEWED 2026-12-07 DTEST5A: kept as if/else to mirror the runner branch structure line by line
    FixArgs:= ['lint-all', '--db', Db, '--enable', Rule, '--fix', '--fix-rule', Rule, '--apply', '--no-backup', '--rsvars', T5_RSVARS,
      '--project', Proj, '--compile-gate']
  else
    FixArgs:= ['lint', '--in', UnitF, '--db', Db, '--enable', Rule, '--fix', '--fix-rule', Rule, '--apply', '--no-backup', '--rsvars',
      T5_RSVARS, '--project', Proj, '--compile-gate'];
  if not ViaLintAll then
    FixArgs:= FixArgs + Ex2;
  var Fix: TDLProcResult:= T5S5.GatedEng(FixArgs, D);
  pRec.Add(Id[1], Fix.ExitCode = 0, Format('exit=%d %s', [Fix.ExitCode, Copy(Fix.Both, Length(Fix.Both) - TAIL, TAIL)]));
  var Exp: TBytes:= TFile.ReadAllBytes(TPath.Combine(CaseDir, 'FoUnit.expected.pas'));
  var Got: TBytes:= TFile.ReadAllBytes(UnitF);
  pRec.Add(Id[2], (Length(Exp) = Length(Got)) and ((Length(Exp) = 0) or CompareMem(@Exp[0], @Got[0], Length(Exp))), 'see ' + UnitF);
  var B: string:= T5S5.MsBuild(Proj, 'Win32', D, '').Both;
  pRec.Add(Id[3], B.Contains('BUILD_EXITCODE=0') and not TRegEx.IsMatch(B, 'error E\d+', [roIgnoreCase]), Copy(B, Length(B) - TAIL, TAIL));
  T5S5.Eng(['index', '--project', Proj, '--db', Db, '--library-db', 'none'], D);
  var After: Integer:= CountFindings(Db, UnitF, Rule, Ex2, D);
  pRec.Add(Id[4], After = Leave, Format('%d finding(s) left (expected %d)', [After, Leave]));
end;

procedure TDLT5as5FixOldFixersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not T5S5.HasDelphi then
    Exit;
  var Found: string:= '';
  for var Dir: string in TDirectory.GetDirectories(TDLPaths.Repo('tests\autofix'), 'v151-FIX-OLD-*') do
    if TFile.Exists(TPath.Combine(Dir, 'case.txt')) then
      Found:= Found + TPath.GetFileName(Dir).Substring(Length('v151-FIX-OLD-')) + ' ';
  var Pinned: string:= string.Join(' ', CASES) + ' ';
  var Tmp: string:= TDLWorkDir.New('t5as5fixold');
  var Saved: string:= GetEnvironmentVariable(ENV_UNGATED);
  SetEnvironmentVariable(ENV_UNGATED, '1');
  try
    for var C: string in CASES do
    begin
      if SameText(Found, Pinned) then
        RunCase(FRec, Tmp, C)
      else
      begin
        for var S: string in Ids(C) do
          FRec.Add(S, False, 'the case list changed: found [' + Found + '], twin pins [' + Pinned + ']');
      end;
    end;
  finally
    SetEnvironmentVariable(ENV_UNGATED, PChar(Saved));
    TDLWorkDir.Drop(Tmp);
  end;
end;

procedure TDLT5as5FixOldFixersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as5FixOldFixersTest.FixOldCheck(const pId: string);
begin
  if not T5S5.HasDelphi then
    Assert.Pass('SKIP: no rsvars.bat (' + T5_RSVARS + ')');
  FRec.AssertCheck(pId);
end;

procedure RegisterIds;
begin
  var All: TArray<string>:= [];
  for var C: string in CASES do
    All:= All + Ids(C);
  TC4Registry.Add('FixOldCheck', All);
end;

initialization
  RegisterIds;
  TDUnitX.RegisterTestFixture(TDLT5as5FixOldFixersTest);

end.
