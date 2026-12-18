unit DLT.T3s9.V152FixLib;

/// <summary>Twin of run_v152_FIXLIB.ps1 (1.52 FIXLIB, ruling B9h): `lint FILE --fix` WITHOUT --fix-rule opens the library store, so the with-statement fixer can resolve a class target's ancestors (TObject) instead of declining every class with unresolved-ancestor. (a) a library DB plans the class with (line 48); (b) --library-db none declines it while the record with (line 70) is still planned; (c) a real --fix-line 48 --apply goes through the compile gate and the result still compiles and prints what the untouched program printed; (d) no --library-db reads the manifest's platform library, once per fix run.</summary>
/// <remarks>13 checks as the runner (1:1): the baseline and (c) compile checks build tests\fixtures\refactor\unwith with rsvars + msbuild through the machine-wide dcc gate (TT4e9.GatedBat). The runner's platform library is a scratch copy of the machine library (TT3s5bLib). (d) passes with the SKIP text when the manifest the engine finds names no platform library, as the runner prints SKIP. No rsvars.bat or no library: every check passes with the SKIP text (the runner exits 0 with SKIP).</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_FIXLIB.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V152FixLibTest = class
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
  DLT.T3s8.Common,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d706 -- REVIEWED 2026-12-18 TESTCONVBP: test twin: TT4eDcc.Available comes from DLT.T4e.Dcc by design, as in the sibling twins
  DLT.T4e9.Common;

const
  FIXTURE_REL = 'tests\fixtures\refactor\unwith';
  CLASS_WITH_LINE = 48;
  RECORD_WITH_LINE = 70;
  ENV_HIDDEN = 'UW_HIDDEN';
  ID_BASE = 'baseline program runs';
  ID_FIXTURE = 'fixture: line 48 is the class with, line 70 the record with';
  ID_A = '(a) library DB: the class with (line 48) has an edit';
  ID_B1 = '(b) no library: the class with (line 48) is declined';
  ID_B2 = '(b) POSITIVE CONTROL: no library, the record with (line 70) is still planned';
  ID_D1 = '(d) no --library-db: the manifest library resolves the class with (line 48) -- it has an edit';
  ID_D2 = '(d) the platform library is opened once per fix run (one NOTE line)';
  ID_D3 = '(d) the dry run (no --apply) writes nothing';
  ID_C1 = '(c) --apply exits 0';
  ID_C2 = '(c) the write went through the compile gate';
  ID_C3 = '(c) the with at line 48 is gone';
  ID_C4 = '(c) it is not a no-op: the file changed';
  ID_C5 = '(c) the result compiles and prints what the untouched program printed';
  GOLDEN_MARK = 'field-chain 11 ';

function Ids: TArray<string>;
begin
  Result:= [ID_BASE, ID_FIXTURE, ID_A, ID_B1, ID_B2, ID_D1, ID_D2, ID_D3, ID_C1, ID_C2, ID_C3, ID_C4, ID_C5];
end;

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

/// <summary>The runners' Build-And-Run: msbuild UwDemo.dproj (Debug, Win64, UW_HIDDEN=hidden) through the gate, then runs the exe.</summary>
function BuildAndRun(const pDir: string): string;
begin
  TT4e9.GatedBat(pDir, '_b.bat', ['cd /d "' + pDir + '"', 'set UW_HIDDEN=hidden', 'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal UwDemo.dproj']);
  var Exe: string:= TPath.Combine(pDir, 'Win64\Debug\UwDemo.exe');
  if not TFile.Exists(Exe) then
    raise EInOutError.Create('the fixture did not build in ' + pDir);
  Result:= TDLProcess.Run(Exe, [], pDir).StdOut;
end;

procedure TDLT3s9V152FixLibTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
    FSkip:= 'SKIP: no rsvars.bat (the runner prints SKIP and exits 0)'
  else if not TT3s5bLib.Available then
    FSkip:= 'SKIP: no platform library (the runner prints SKIP and exits 0)';
  if FSkip <> '' then
    Exit;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9fixlib');
  var Old: string:= TT3s8.SwapEnv(ENV_HIDDEN, 'hidden');
  try
    try
      var Lib: string:= TT3s5bLib.Path;
      Fx.CopyFixture(FIXTURE_REL, 'base');
      var Golden: string:= BuildAndRun(Fx.P('base'));
      FRec.Add(ID_BASE, C4Rx(Golden, GOLDEN_MARK), Golden);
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
      // (d) no --library-db: the manifest platform library, opened once; a dry run writes nothing
      var Before: string:= THashSHA2.GetHashStringFromFile(Cases);
      Plan:= TT3.Go(Fx, ['lint', Cases, '--fix', '--db', DbDry]).Both;
      if C4Rx(Plan, 'names no platform library') then
        for var Id: string in [ID_D1, ID_D2, ID_D3] do
          FRec.Add(Id, True, 'SKIP (d): the manifest the engine finds names no platform library')
      else
      begin
        var Notes: Integer:= C4Cnt(Plan, 'no --library-db given; the proof reads the manifest platform library');
        FRec.Add(ID_D1, C4Rx(Plan, Format('replace lines %d\.\.', [CLASS_WITH_LINE])), Plan);
        FRec.Add(ID_D2, Notes = 1, 'NOTE lines: ' + Notes.ToString);
        FRec.Add(ID_D3, THashSHA2.GetHashStringFromFile(Cases) = Before, 'the dry run changed the file');
      end;
      // (c) a real apply of the class with
      Fx.CopyFixture(FIXTURE_REL, 'apply');
      var Apply: string:= Fx.P('apply');
      IndexCopy(Fx, Apply);
      var Fix: TDLProcResult:= TT3.Go(Fx, ['lint', TPath.Combine(Apply, 'UwCases.pas'), '--fix', '--db', TPath.Combine(Apply, 'uw.sqlite'), '--library-db', Lib,
        '--fix-line', IntToStr(CLASS_WITH_LINE), '--apply']);
      FRec.Add(ID_C1, Fix.ExitCode = 0, 'exit ' + IntToStr(Fix.ExitCode) + #10 + Fix.Both);
      FRec.Add(ID_C2, C4Rx(Fix.Both, 'compile gate'), Fix.Both);
      var After: TArray<string>:= TFile.ReadAllLines(TPath.Combine(Apply, 'UwCases.pas'));
      FRec.Add(ID_C3, not C4Rx(After[CLASS_WITH_LINE - 1], '^\s*with\b'), After[CLASS_WITH_LINE - 1]);
      FRec.Add(ID_C4, THashSHA2.GetHashStringFromFile(TPath.Combine(Apply, 'UwCases.pas')) <> THashSHA2.GetHashStringFromFile(TDLPaths.Repo(FIXTURE_REL + '\UwCases.pas')));
      var Printed: string:= BuildAndRun(Apply);
      FRec.Add(ID_C5, Printed = Golden, Printed);
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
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
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FixLibCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT3s9V152FixLibTest);

end.
