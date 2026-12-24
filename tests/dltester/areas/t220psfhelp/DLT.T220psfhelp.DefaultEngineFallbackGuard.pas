unit DLT.T220psfhelp.DefaultEngineFallbackGuard;

/// <summary>Twin of run_default_engine_fallback_guard.ps1 (GD, wave 148): a guard whose default engine is the deployed exe must fall back to the worktree's own Debug build, and the reverse for the Debug-default cyclefix guards.</summary>
/// <remarks>Runner checks -> tests, 1:1 (5). Check A: the `-Exe` default expression of every tests\autotest\run_*.ps1 that takes it from a lib helper (the last run_cyclefix_*.ps1 is retired, PS26-05; the label keeps its name for the parity map; body form
/// `if (-not $Exe) { $Exe = &lt;expr&gt; }`, read by a regex where the runner used the PowerShell AST) is evaluated in a pwsh child (owner ruling 2026-12-21,
/// PWSH-SPAWN-ALLOWED.txt) against a scratch tree holding stub exes in the three states (none / only Debug / only deployed); the Get-FreshEngineExe form
/// must refuse with exit 2 and 'no build of this tree' when no build exists, whatever else exists. Check B: RegistryGuardEngine
/// of DLT.Ps2606a.FeatureRegistryGuard (native since 2.6 PS26-06A) on the same scratch tree. Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_default_engine_fallback_guard.ps1 twin.</summary>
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
  System.Classes,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T220psfhelp.Common,
  DLT.Ps2606a.FeatureRegistryGuard;

const
  ID_A = 'A cyclefix -Exe defaults fall back both ways';
  ID_B1 = 'B registry guard carries the fallback block';
  ID_B2 = 'B neither engine: GUARD BROKEN naming both paths, exit 1';
  ID_B3 = 'B only Debug build: it is chosen';
  ID_B4 = 'B both present: deployed wins';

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

/// <summary>The pipeline value of a child run: its last stdout line that is not a WARNING line.</summary>
function LastValue(const pStdOut: string): string;
begin
  Result:= '';
  for var L: string in pStdOut.Split([#10]) do
  begin
    var T: string:= Trim(L);
    if (T <> '') and not T.StartsWith('WARNING') then Result:= T;
  end;
end;

function RunProbe(const pFile: string; const pArg: string): TDLProcResult;
begin
  Result:= PsfRunScript(PsfPwshExe, pFile, [pArg]);
end;

procedure TDLT220psfhelpDefaultEngineFallbackGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('psfdefeng');
  try
    var Tmp: string:= Fx.P('tmp');
    var Tests: string:= TPath.Combine(Tmp, 'tests\autotest');
    TDirectory.CreateDirectory(TPath.Combine(Tests, 'lib'));
    for var Helper: string in TArray<string>.Create('FreshEngineExe.ps1', 'RunnerDefaultExe.ps1') do
      TFile.Copy(TDLPaths.Repo('tests\autotest\lib\' + Helper), TPath.Combine(Tests, 'lib\' + Helper));
    var Deployed: string:= TPath.Combine(Tmp, 'third_party\dll-win64\drag-lint.exe');
    var Built: string:= TPath.Combine(Tmp, 'src\cli\Win64\Debug\drag-lint.exe');
    var Probe: string:= TPath.Combine(Tmp, 'probe-exe.ps1');

    // ---- A: every runner whose -Exe default comes from a lib helper
    var Bad: string:= '';
    var Checked: Integer:= 0;
    for var S: string in TDirectory.GetFiles(TDLPaths.Repo('tests\autotest'), 'run_*.ps1') do
    begin
      var Expr: string:= ExeDefault(S);
      if not Expr.Contains('RunnerDefaultExe') and not Expr.Contains('Get-FreshEngineExe') then Continue; // a plain path names the Debug build on purpose
      Inc(Checked);
      TFile.WriteAllText(Probe, 'param($r) $env:DRAGLINT_EXE = ''''''''; & { param($PSScriptRoot) ' + Expr + ' } $r', TEncoding.ASCII);
      var Ok: Boolean;
      if Expr.Contains('Get-FreshEngineExe') then
      begin
        SetStub(Deployed, False);
        SetStub(Built, True);
        var OnlyBuilt: TDLProcResult:= RunProbe(Probe, Tests);
        SetStub(Built, False);
        var Nb: TDLProcResult:= RunProbe(Probe, Tests);
        SetStub(Deployed, True);
        var Dp: TDLProcResult:= RunProbe(Probe, Tests);
        Ok:= EndsText('src\cli\Win64\Debug\drag-lint.exe', LastValue(OnlyBuilt.StdOut)) and (Nb.ExitCode = 2) and (Dp.ExitCode = 2)
          and Nb.Both.Contains('no build of this tree') and Dp.Both.Contains('no build of this tree');
      end
      else
      begin
        SetStub(Deployed, False);
        SetStub(Built, False);
        var None: string:= LastValue(RunProbe(Probe, Tests).StdOut);
        SetStub(Built, True);
        var OnlyBuilt: string:= LastValue(RunProbe(Probe, Tests).StdOut);
        SetStub(Built, False);
        SetStub(Deployed, True);
        var OnlyDeployed: string:= LastValue(RunProbe(Probe, Tests).StdOut);
        Ok:= EndsText('src\cli\Win64\Debug\drag-lint.exe', OnlyBuilt) and EndsText('third_party\dll-win64\drag-lint.exe', OnlyDeployed) and EndsText('drag-lint.exe', None);
      end;
      if not Ok then Bad:= Bad + (if Bad = '' then '' else ',') + ExtractFileName(S);  // dl:ok concat-in-loop@9ebd -- test code: loop bounded by a handful of fixture lines/files, quadratic cost irrelevant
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
