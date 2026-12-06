unit DLT.T3s9.V152FixLib;

/// <summary>Twin of run_v152_FIXLIB.ps1 (1.52 FIXLIB, ruling B9h) - PARTIAL: `lint FILE --fix` WITHOUT --fix-rule opens the library store, so the with-statement fixer can resolve a class target's ancestors (TObject) instead of declining every class with unresolved-ancestor. Fixture tests\fixtures\refactor\unwith (UwCases.pas: line 48 is `with FOwner.Stable do`, a CLASS target; line 70 a record target). (a) with a library DB the dry run plans an edit for line 48; (b) --library-db none declines line 48 (positive control: the record with at line 70 is still planned); (c) a real --fix-line 48 --apply exits 0, the with is gone and the file changed.</summary>
/// <remarks>7 of the runner's 9 checks -> 7 tests: the fixture line check, (a), (b) x2, (c) exit / with gone / file changed. NOT twinned (stay in the runner; they need dcc through rsvars + msbuild): "baseline program runs" and "(c) the result compiles and prints what the untouched program printed". The library DB is the ONE scratch copy of library-Win64.sqlite per DLTester1 process (DLT.T3s5b.Common TT3s5bLib.Path, owner ruling 2026-12-05; the real library DB is never opened by an engine) and is deleted at the end of the run; the twin SKIPs (Assert.Pass) when the platform library is not installed, as the runner prints SKIP. UW_HIDDEN is unset for the index call and 'hidden' for the fix calls, as in the runner (DLT.T3s8.Common SwapEnv). Every engine call is a SPAWNED engine (DLT.T3s1.Common TT3.Go, stdout and stderr merged). Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_FIXLIB.ps1 twin (PARTIAL).</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V152FixLibTest = class
  strict private
    FRec: TC4Rec;
    FSkip: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FixLibCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s5b.Common,
  DLT.T3s8.Common;

const
  FIXTURE_REL = 'tests\fixtures\refactor\unwith';
  CLASS_WITH_LINE = 48;
  RECORD_WITH_LINE = 70;
  ENV_HIDDEN = 'UW_HIDDEN';
  ID_FIXTURE = 'fixture: line 48 is the class with, line 70 the record with';
  ID_A = '(a) library DB: the class with (line 48) has an edit';
  ID_B1 = '(b) no library: the class with (line 48) is declined';
  ID_B2 = '(b) POSITIVE CONTROL: no library, the record with (line 70) is still planned';
  ID_C1 = '(c) --apply exits 0';
  ID_C2 = '(c) the with at line 48 is gone';
  ID_C3 = '(c) it is not a no-op: the file changed';

/// <summary>The runners' Invoke-Index: `index --project DIR\UwDemo.dproj --db DIR\uw.sqlite` with UW_HIDDEN unset.</summary>
procedure IndexCopy(pFx: TC4Fx; const pDir: string);
begin
  var Old: string:= TT3s8.SwapEnv(ENV_HIDDEN, #0);
  try
    var R: TDLProcResult:= TT3.Go(pFx, ['index', '--project', TPath.Combine(pDir, 'UwDemo.dproj'), '--db', TPath.Combine(pDir, 'uw.sqlite')]);
    if R.ExitCode <> 0 then
      raise EInOutError.Create('index failed in ' + pDir);
  finally
    TT3s8.SwapEnv(ENV_HIDDEN, Old);
  end;
end;

procedure TDLT3s9V152FixLibTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= not TT3s5bLib.Available;
  if FSkip then
    Exit;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9fixlib');
  var Old: string:= TT3s8.SwapEnv(ENV_HIDDEN, 'hidden');
  try
    var Lib: string:= TT3s5bLib.Path;
    Fx.CopyFixture(FIXTURE_REL, 'dry');
    var Dry: string:= Fx.P('dry');
    IndexCopy(Fx, Dry);
    var Src: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Dry, 'UwCases.pas'));
    FRec.Add(ID_FIXTURE, C4Rx(Src[CLASS_WITH_LINE - 1], '^\s*with FOwner\.Stable do') and C4Rx(Src[RECORD_WITH_LINE - 1], '^\s*with FPt do'),
      Src[CLASS_WITH_LINE - 1] + ' | ' + Src[RECORD_WITH_LINE - 1]);
    var Cases: string:= TPath.Combine(Dry, 'UwCases.pas');
    var DbDry: string:= TPath.Combine(Dry, 'uw.sqlite');
    // (a) with a library DB the class with is planned
    var Plan: string:= TT3.Go(Fx, ['lint', Cases, '--fix', '--db', DbDry, '--library-db', Lib]).Both;
    FRec.Add(ID_A, C4Rx(Plan, Format('replace lines %d\.\.', [CLASS_WITH_LINE])), Plan);
    // (b) decline + positive control
    Plan:= TT3.Go(Fx, ['lint', Cases, '--fix', '--db', DbDry, '--library-db', 'none']).Both;
    FRec.Add(ID_B1, not C4Rx(Plan, Format('replace lines %d\.\.', [CLASS_WITH_LINE])), Plan);
    FRec.Add(ID_B2, C4Rx(Plan, Format('replace lines %d\.\.', [RECORD_WITH_LINE])), Plan);
    // (c) a real apply of the class with
    Fx.CopyFixture(FIXTURE_REL, 'apply');
    var Apply: string:= Fx.P('apply');
    IndexCopy(Fx, Apply);
    var Fix: TDLProcResult:= TT3.Go(Fx, ['lint', TPath.Combine(Apply, 'UwCases.pas'), '--fix', '--db', TPath.Combine(Apply, 'uw.sqlite'), '--library-db', Lib,
      '--fix-line', IntToStr(CLASS_WITH_LINE), '--apply']);
    FRec.Add(ID_C1, Fix.ExitCode = 0, 'exit ' + IntToStr(Fix.ExitCode) + #10 + Fix.Both);
    var After: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Apply, 'UwCases.pas'));
    FRec.Add(ID_C2, not C4Rx(After[CLASS_WITH_LINE - 1], '^\s*with\b'), After[CLASS_WITH_LINE - 1]);
    FRec.Add(ID_C3, THashSHA2.GetHashStringFromFile(TPath.Combine(Apply, 'UwCases.pas')) <> THashSHA2.GetHashStringFromFile(TDLPaths.Repo(FIXTURE_REL + '\UwCases.pas')));
  finally
    TT3s8.SwapEnv(ENV_HIDDEN, Old);
    Fx.Free;
  end;
end;

procedure TDLT3s9V152FixLibTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V152FixLibTest.T1FixLibCheck(const pId: string);
begin
  if FSkip then
    Assert.Pass('SKIP: no platform library (the runner prints SKIP and exits 0)');
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FixLibCheck', [ID_FIXTURE, ID_A, ID_B1, ID_B2, ID_C1, ID_C2, ID_C3]);
  TDUnitX.RegisterTestFixture(TDLT3s9V152FixLibTest);

end.
