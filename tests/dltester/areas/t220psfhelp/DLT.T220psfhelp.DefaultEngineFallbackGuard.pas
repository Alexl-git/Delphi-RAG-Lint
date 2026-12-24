unit DLT.T220psfhelp.DefaultEngineFallbackGuard;

/// <summary>A script test that looks for its engine itself takes the one that was asked for, else this tree's; the registry guard picks the deployed engine, else the build, else says that there is none.</summary>
/// <remarks>From run_default_engine_fallback_guard.ps1 (GD, wave 148). Check A reads the -Exe default of every tests\autotest\run_*.ps1; check B calls RegistryGuardEngine of
/// DLT.Ps2606a.FeatureRegistryGuard on a scratch tree holding stub engines. The default of the tester itself is DLT.Ps2508.TailsDefaultExe. Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Which engine a guard takes when none is named.</summary>
  [TestFixture]
  [Category('t220psfhelp')]
  TDLT220psfhelpDefaultEngineFallbackGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole guard once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure DefaultEngineCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Ps2606a.FeatureRegistryGuard;

const
  ID_A = 'A every -Exe default names an engine of this tree; one that honours DRAGLINT_EXE falls back to both';
  ID_B1 = 'B registry guard carries the fallback block';
  ID_B2 = 'B neither engine: GUARD BROKEN naming both paths, exit 1';
  ID_B3 = 'B only Debug build: it is chosen';
  ID_B4 = 'B both present: deployed wins';
  OWN_BUILD = '$PSScriptRoot\..\..\src\cli\Win64\Debug\drag-lint.exe';
  OWN_DEPLOYED = '$PSScriptRoot\..\..\third_party\dll-win64\drag-lint.exe';

function CheckIds: TArray<string>;
begin
  Result:= [ID_A, ID_B1, ID_B2, ID_B3, ID_B4];
end;

procedure SetStub(const pPath: string; pOn: Boolean);
begin
  if pOn then
  begin
    TDirectory.CreateDirectory(ExtractFilePath(pPath));
    TFile.WriteAllText(pPath, 'stub', TEncoding.ASCII);
  end
  else if TFile.Exists(pPath) then TFile.Delete(pPath);  // dl:ok stat-gated-destructive@3383 -- test cleanup of its own temp file, a failed stat only leaves that temp file behind
end;

/// <summary>Body-form default of the runner's Exe parameter ('' when the script has none).</summary>
function ExeDefault(const pScript: string): string;
begin
  Result:= '';
  for var L: string in TFile.ReadAllLines(pScript) do
  begin
    var M: TMatch:= TRegEx.Match(L, '^\s*if \(-not \$Exe\) \{ \$Exe = (.+?) \}\s*(?:#.*)?$');  // dl:ok regex-created-in-loop@14ad -- REVIEWED 2026-12-24 INTPS26: test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
    if M.Success then Exit(M.Groups[1].Value);
  end;
end;

procedure TDLT220psfhelpDefaultEngineFallbackGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('psfdefeng');
  try
    var Tmp: string:= Fx.P('tmp');
    var Deployed: string:= TPath.Combine(Tmp, 'third_party\dll-win64\drag-lint.exe');
    var Built: string:= TPath.Combine(Tmp, 'src\cli\Win64\Debug\drag-lint.exe');

    // ---- A: the -Exe default of the script tests
    var Bad: string:= '';
    var Checked: Integer:= 0;
    for var S: string in TDirectory.GetFiles(TDLPaths.Repo('tests\autotest'), 'run_*.ps1') do
    begin
      var Expr: string:= ExeDefault(S);
      if Expr = '' then Continue;
      Inc(Checked);
      var Own: Boolean:= Expr.Contains(OWN_BUILD);
      if Expr.Contains('DRAGLINT_EXE') then Own:= Own and Expr.Contains(OWN_DEPLOYED);
      if not Own then Bad:= Bad + (if Bad = '' then '' else ',') + ExtractFileName(S);  // dl:ok concat-in-loop@f289 -- test code: loop bounded by a handful of fixture lines/files, quadratic cost irrelevant
    end;
    FRec.Add(ID_A, (Bad = '') and (Checked >= 1), Format('(%d scripts, bad: %s)', [Checked, Bad]));

    // ---- B: the native registry guard's engine choice on the scratch tree
    var Why: string;
    SetStub(Deployed, False);
    SetStub(Built, False);
    FRec.Add(ID_B1, RegistryGuardEngine(Tmp, 'X:\asked.exe', Why) = 'X:\asked.exe', 'an engine that was asked for must be taken as it is');
    var O0: string:= RegistryGuardEngine(Tmp, '', Why);
    FRec.Add(ID_B2, (O0 = '') and Why.Contains('GUARD BROKEN') and Why.Contains(Deployed) and Why.Contains(Built), O0 + ' ' + Why);
    SetStub(Built, True);
    var O1: string:= RegistryGuardEngine(Tmp, '', Why);
    FRec.Add(ID_B3, O1 = Built, O1);
    SetStub(Deployed, True);
    var O2: string:= RegistryGuardEngine(Tmp, '', Why);
    FRec.Add(ID_B4, O2 = Deployed, O2);
  finally
    Fx.Free;
  end;
end;

procedure TDLT220psfhelpDefaultEngineFallbackGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psfhelpDefaultEngineFallbackGuardTest.DefaultEngineCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('DefaultEngineCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT220psfhelpDefaultEngineFallbackGuardTest);

end.
