unit DLT.Ps2508.TailsDefaultExe;

/// <summary>Twin of run_v166_TAILS_runner_default_exe.ps1 (1.66 TAILS166, GH166-B note): the PowerShell helper tests\autotest\lib\RunnerDefaultExe.ps1 picks DRAGLINT_EXE, this tree's dll-win64 engine, this tree's Debug build, else prints a clear stderr line; and no runner keeps the old dll-win64-only default line.</summary>
/// <remarks>Same checks as the runner, one test each (8 plus a final PASS line). A: the helper is copied into a fake tree (a TC4Fx scratch folder) and run there in a pwsh child (owner ruling 2026-12-21, tests\dltester\parity\PWSH-SPAWN-ALLOWED.txt: the helper stays PowerShell, the pwsh child goes through DLT.T220psfhelp.Common) with DRAGLINT_EXE unset, then set; each candidate wins in its turn. B: a sweep of this tree's tests\autotest\run_*.ps1 for the old default line, with a positive control that at least one runner with an exe default calls the helper. No engine needed. Category ps2508. The child's DRAGLINT_EXE is set around each spawn and restored at once; not thread-safe.</remarks>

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
  DLT.Paths,
  DLT.Process,
  DLT.T220psfhelp.Common;

const
  ID_HELPER = 'helper exists';
  ID_A1_ERR = 'A1 nothing built: stderr names the fix (build / DRAGLINT_EXE / -Exe)';
  ID_A1_OUT = 'A1 nothing built: prints the dll-win64 path';
  ID_A2 = 'A2 lane worktree (own Debug build only) -> the Debug build';
  ID_A3 = 'A3 deployed exe present -> dll-win64 (main-tree default unchanged)';
  ID_A4 = 'A4 DRAGLINT_EXE wins';
  ID_A5 = 'A5 DRAGLINT_EXE naming no file is ignored';
  ID_B_SWEEP = 'B no runner keeps the dll-win64-only default';
  ID_B_CTRL = 'B positive control: at least 1 runner with an exe default calls the helper';
  ID_PASS = 'v166 TAILS runner default exe: PASS';
  ENV_EXE = 'DRAGLINT_EXE';
  HELPER_REL = 'tests\autotest\lib\RunnerDefaultExe.ps1';
  ENGINE_NAME = 'drag-' + 'lint.exe';
  DEP_DIR = 'third_party\dll-' + 'win64';
  DBG_DIR = 'src\cli\Win64\Debug';
  // Split so this unit never reads as the old line, nor as an exe literal, to the sweeps that scan sources.
  OLD_LINE = 'if (-not $Exe) { $Exe = "$PSScriptRoot\..\..\third_party\' + 'dll-win64\drag-' + 'lint.exe" }';
  RE_EXE_DEFAULT = '(?m)^if \(-not \$Exe\)';
  MAX_NAMES = 5;

type
  /// <summary>stdout and stderr of one helper run.</summary>
  TAsk = record
    /// <summary>Trimmed stdout.</summary>
    Output: string;
    /// <summary>stderr.</summary>
    Err: string;
  end;

/// <summary>Runs the fake tree's helper in a pwsh child with DRAGLINT_EXE as given ('' = unset), restored afterwards.</summary>
/// <param name="pHelper">The helper copy in the fake tree.</param>
/// <param name="pExe">The child's DRAGLINT_EXE; '' unsets it.</param>
/// <returns>The child's output.</returns>
function Ask(const pHelper, pExe: string): TAsk;
begin
  var Had: Boolean:= GetEnvironmentVariable(PChar(ENV_EXE), nil, 0) > 0;
  var Saved: string:= GetEnvironmentVariable(ENV_EXE);
  if pExe = '' then
    SetEnvironmentVariable(PChar(ENV_EXE), nil)
  else
    SetEnvironmentVariable(PChar(ENV_EXE), PChar(pExe));
  try
    var P: TDLProcResult:= PsfRunCommand('& ' + PsfQ(pHelper));
    Result.Output:= P.StdOut.Trim;
    Result.Err:= P.StdErr;
  finally
    if Had then
      SetEnvironmentVariable(PChar(ENV_EXE), PChar(Saved))
    else
      SetEnvironmentVariable(PChar(ENV_EXE), nil);
  end;
end;

procedure Touch(const pPath: string);
begin
  TDirectory.CreateDirectory(TPath.GetDirectoryName(pPath));
  TFile.WriteAllText(pPath, 'x');
end;

procedure CheckHelper(pRec: TC4Rec; const pHelper: string);
begin
  var Fx: TC4Fx:= TC4Fx.Create('ps2508rdx');
  try
    var W: string:= Fx.Work;
    var Lib: string:= TPath.Combine(W, 'tests\autotest\lib');
    TDirectory.CreateDirectory(Lib);
    if TFile.Exists(pHelper) then
      TFile.Copy(pHelper, TPath.Combine(Lib, TPath.GetFileName(pHelper)));
    var Fh: string:= TPath.Combine(Lib, TPath.GetFileName(pHelper));
    var Dep: string:= TPath.Combine(TPath.Combine(W, DEP_DIR), ENGINE_NAME);
    var Dbg: string:= TPath.Combine(TPath.Combine(W, DBG_DIR), ENGINE_NAME);
    var Pin: string:= TPath.Combine(TPath.Combine(W, 'pinned'), ENGINE_NAME);
    var R: TAsk:= Ask(Fh, '');
    pRec.Add(ID_A1_ERR, R.Err.Contains('not found') and R.Err.Contains('-Exe'), 'stderr: ' + R.Err.Trim);
    pRec.Add(ID_A1_OUT, SameText(R.Output, Dep), 'got ' + R.Output);
    Touch(Dbg);
    R:= Ask(Fh, '');
    pRec.Add(ID_A2, SameText(R.Output, Dbg), 'got ' + R.Output);
    Touch(Dep);
    R:= Ask(Fh, '');
    pRec.Add(ID_A3, SameText(R.Output, Dep), 'got ' + R.Output);
    Touch(Pin);
    R:= Ask(Fh, Pin);
    pRec.Add(ID_A4, SameText(R.Output, Pin), 'got ' + R.Output);
    R:= Ask(Fh, TPath.Combine(TPath.Combine(W, 'nope'), ENGINE_NAME));
    pRec.Add(ID_A5, SameText(R.Output, Dep), 'got ' + R.Output);
  finally
    Fx.Free;
  end;
end;

procedure CheckSweep(pRec: TC4Rec);
begin
  var Left: TList<string>:= TList<string>.Create;
  try
    var NLeft: Integer:= 0;
    var NNew: Integer:= 0;
    var NDflt: Integer:= 0;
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
      if Text.Contains('lib\RunnerDefaultExe.ps1') then
        Inc(NNew);
      if DefaultRe.IsMatch(Text) then
        Inc(NDflt);
    end;
    pRec.Add(ID_B_SWEEP, NLeft = 0, Format('%d left%s', [NLeft, if Left.Count > 0 then ': ' + string.Join(', ', Left.ToArray) else '']));
    pRec.Add(ID_B_CTRL, (NDflt > 0) and (NNew >= 1), Format('%d of %d', [NNew, NDflt]));
  finally
    Left.Free;
  end;
end;

procedure TDLPs2508TailsDefaultExeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Helper: string:= TDLPaths.Repo(HELPER_REL);
  FRec.Add(ID_HELPER, TFile.Exists(Helper), Helper);
  CheckHelper(FRec, Helper);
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
  TC4Registry.Add('TPs2508TailsDefaultExeCheck', [ID_HELPER, ID_A1_ERR, ID_A1_OUT, ID_A2, ID_A3, ID_A4, ID_A5, ID_B_SWEEP, ID_B_CTRL, ID_PASS]);
  TDUnitX.RegisterTestFixture(TDLPs2508TailsDefaultExeTest);

end.
