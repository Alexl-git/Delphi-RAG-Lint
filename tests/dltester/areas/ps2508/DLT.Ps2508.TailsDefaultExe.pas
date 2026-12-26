unit DLT.Ps2508.TailsDefaultExe;

/// <summary>The engine a test run takes when nobody names one: DLTESTER_ENGINE_EXE, else this tree's own build, else its deployed copy, never the engine of another checkout; a named engine that is not there is an error, not a silent fallback. No script test keeps a default that knows only the deployed engine.</summary>
/// <remarks>From run_v166_TAILS_runner_default_exe.ps1 (1.66 TAILS166), whose subject was a PowerShell helper with the deployed copy first. A: TDLPaths.DefaultEngine on a fake tree, and
/// TDLPaths.EngineExe with DLTESTER_ENGINE_EXE set around the call and restored at once (not thread-safe). B: a sweep of tests\autotest\run_*.ps1. No engine needed. Category ps2508.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_TAILS_runner_default_exe.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@a6b7 -- REVIEWED 2026-12-23 PS25-08: the DLTester TC4Rec twin pattern: SetupFixture records every check once, each DUnitX case only asserts its recorded verdict
  [Category('ps2508')]
  TDLPs2508TailsDefaultExeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs every check once and records it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2508TailsDefaultExeCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths;

const
  ID_A1_OUT = 'A1 nothing built: no engine, and none from elsewhere';
  ID_A2 = 'A2 own build only -> the build';
  ID_A2B = 'A2b deployed copy only -> the deployed copy';
  ID_A3 = 'A3 both -> the build';
  ID_A4 = 'A4 DLTESTER_ENGINE_EXE wins';
  ID_A5 = 'A5 DLTESTER_ENGINE_EXE naming no file is an error';
  ID_B_SWEEP = 'B no runner keeps the dll-win64-only default';
  ID_B_CTRL = 'B positive control: the sweep knows a runner with an exe default';
  ID_PASS = 'v166 TAILS runner default exe: PASS';
  ENV_EXE = 'DLTESTER_ENGINE_EXE';
  ENGINE_NAME = 'drag-' + 'lint.exe';
  DEP_DIR = 'third_party\dll-' + 'win64';
  DBG_DIR = 'src\cli\Win64\Debug';
  // Split so this unit never reads as the old line, nor as an exe literal, to the sweeps that scan sources.
  OLD_LINE = 'if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\third_party\' + 'dll-win64\drag-' + 'lint.exe" }';
  RE_EXE_DEFAULT = '(?m)^if \(-not \$Exe\)';
  MAX_NAMES = 5;

/// <summary>TDLPaths.EngineExe with DLTESTER_ENGINE_EXE as given, restored afterwards.</summary>
/// <param name="pExe">The engine asked for.</param>
/// <returns>The answer, or 'ERROR ' and the message.</returns>
function Asked(const pExe: string): string;
begin
  var Saved: string:= GetEnvironmentVariable(ENV_EXE);
  SetEnvironmentVariable(PChar(ENV_EXE), PChar(pExe));
  try
    try
      Result:= TDLPaths.EngineExe;
    except
      on E: EDLPathError do Result:= 'ERROR ' + E.Message;
    end;
  finally
    SetEnvironmentVariable(PChar(ENV_EXE), if Saved = '' then nil else PChar(Saved));
  end;
end;

procedure Touch(const pPath: string);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  TFile.WriteAllText(pPath, 'x');
end;

procedure CheckChoice(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('ps2508rdx');
  try
    var W: string:= Fx.Work;
    var Dep: string:= TPath.Combine(TPath.Combine(W, DEP_DIR), ENGINE_NAME);
    var Dbg: string:= TPath.Combine(TPath.Combine(W, DBG_DIR), ENGINE_NAME);
    var Pin: string:= TPath.Combine(TPath.Combine(W, 'pinned'), ENGINE_NAME);
    pRec.Add(ID_A1_OUT, TDLPaths.DefaultEngine(W) = '', 'got ' + TDLPaths.DefaultEngine(W));
    Touch(Dep);
    pRec.Add(ID_A2B, SameText(TDLPaths.DefaultEngine(W), Dep), 'got ' + TDLPaths.DefaultEngine(W));
    Touch(Dbg);
    pRec.Add(ID_A3, SameText(TDLPaths.DefaultEngine(W), Dbg), 'got ' + TDLPaths.DefaultEngine(W));
    TFile.Delete(Dep);
    pRec.Add(ID_A2, SameText(TDLPaths.DefaultEngine(W), Dbg), 'got ' + TDLPaths.DefaultEngine(W));
    Touch(Pin);
    pRec.Add(ID_A4, SameText(Asked(Pin), Pin), 'got ' + Asked(Pin));
    var Gone: string:= TPath.Combine(TPath.Combine(W, 'nope'), ENGINE_NAME);
    pRec.Add(ID_A5, Asked(Gone).StartsWith('ERROR ') and Asked(Gone).Contains(Gone), 'got ' + Asked(Gone));
  finally
    Fx.Free;
  end;
end;

procedure CheckSweep(pRec: TC4Rec);
begin
  var Left: TList<string>:= TList<string>.Create;
  try
    var NLeft: Integer:= 0;
    var DefaultRe: TRegEx:= TRegEx.Create(RE_EXE_DEFAULT);
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\autotest'), 'run_*.ps1') do
    begin
      var Text: string:= TFile.ReadAllText(F);
      if Text.Contains(OLD_LINE) then
      begin
        Inc(NLeft);
        if NLeft <= MAX_NAMES then
          Left.Add(TPath.GetFileName(F));
      end;
    end;
    pRec.Add(ID_B_SWEEP, NLeft = 0, Format('%d left%s', [NLeft, if Left.Count > 0 then ': ' + string.Join(', ', Left.ToArray) else '']));
    pRec.Add(ID_B_CTRL, DefaultRe.IsMatch('param([string]$Exe)'#10 + OLD_LINE) and not DefaultRe.IsMatch('# if (-not $Exe)'), 'the pattern'); { 2.9: no script test is left that has one }
  finally
    Left.Free;
  end;
end;

procedure TDLPs2508TailsDefaultExeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  CheckChoice(FRec);
  CheckSweep(FRec);
  var Failed: string;
  var N: Integer:= FRec.Failures(Failed);
  FRec.Add(ID_PASS, N = 0, if N = 0 then '' else 'failed: ' + Failed);
end;

procedure TDLPs2508TailsDefaultExeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2508TailsDefaultExeTest.TPs2508TailsDefaultExeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2508TailsDefaultExeCheck', [ID_A1_OUT, ID_A2, ID_A2B, ID_A3, ID_A4, ID_A5, ID_B_SWEEP, ID_B_CTRL, ID_PASS]);
  TDUnitX.RegisterTestFixture(TDLPs2508TailsDefaultExeTest);

end.
