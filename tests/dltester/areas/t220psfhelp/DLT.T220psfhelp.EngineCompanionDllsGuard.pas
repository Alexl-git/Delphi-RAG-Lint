unit DLT.T220psfhelp.EngineCompanionDllsGuard;

/// <summary>An engine without its DLLs is found out before a test starts it; a private engine copy brings everything but the machine's manifest; no error box can stop a battery; build\stage-engine.ps1 refreshes the tool programs.</summary>
/// <remarks>From run_engine_companion_dlls_guard.ps1 (LENG v158). Synthetic engine folders, never started, and one copy of the real engine, started once. TDLBEngine (MissingCompanions, Hermetic, NoErrorPopup) runs
/// in this process; stage-engine.ps1 is PowerShell and runs in a pwsh child (PWSH-SPAWN-ALLOWED.txt). The scan for scripts that copy an engine without
/// its DLLs reads every .ps1 below tests, build and tools. Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The DLLs beside an engine.</summary>
  [TestFixture]
  [Category('t220psfhelp')]
  TDLT220psfhelpEngineCompanionDllsGuardTest = class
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
    procedure CompanionDllsCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.Math,
  System.Types,
  System.RegularExpressions,
  System.Generics.Collections,
  DLB.Engine,
  DLT.Process,
  DLT.Paths,
  DLT.T220psfhelp.Common;

const
  ID_FULL = 'full folder passes';
  ID_ALONE = 'exe alone FAILS (positive control)';
  ID_NAMES = 'message names tree-sitter and sqlite3';
  ID_NOTS = 'full copy minus tree-sitter DLLs FAILS (positive control)';
  ID_NOEXE = 'missing exe FAILS';
  ID_RETURNS = 'returns the copied exe path';
  ID_COPIES = 'copies DLLs, tool exes, castlib';
  ID_RULES = 'copies rules\';
  ID_BAK = 'skips *.bak*';
  ID_COPYOK = 'copy passes the companion check';
  ID_NOJSON = 'M5 the copy has NO drag-lint.json (the planted manifest stays behind)';
  ID_RUNS = 'M5 default copy runs';
  ID_NOCOPY = 'M5 CONTROL: an engine without a manifest beside it is used where it is';
  ID_MODE1 = 'SEM_FAILCRITICALERRORS set';
  ID_MODE2 = 'SEM_NOOPENFILEERRORBOX set';
  ID_STAGE0 = 'stage-engine exit 0';
  ID_STAGECFG = 'stale drag-lint-config.exe refreshed';
  ID_STAGEKEEP = 'newer deployed drag_lint_graph.exe NOT downgraded';
  ID_STAGEEXE = 'drag-lint.exe itself staged';
  ID_STAGEDEF = 'stale drag-lint-config.exe refreshed from src\config\Win64\<Config> by default (no -ToolsSourceDir)';
  ID_BAT = 'build_draglint_win64.bat stages the engine through stage-engine.ps1 (tool refresh rides on it)';
  ID_SCAN1 = 'scanner flags a synthetic exe-alone copy (positive control)';
  ID_SCAN2 = 'scanner accepts exe + dll copy';
  ID_SCAN = 'no script copies drag-lint.exe without DLLs';
  ID_DOCSYNC = 'the docs-sync guard validates the companions of its engine';
  ID_EXEMPT = 'docs-sync exemptions TSV is present (control: fails when its verb rows are missing)';

procedure Put(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFilePath(pPath));
  TFile.WriteAllText(pPath, pText, TEncoding.ASCII);
end;

function FindExeAloneCopies(const pLines: TArray<string>): TArray<Integer>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], '^\s*Copy-Item\b.*(drag-lint\.exe|\$exe\b|\$exePath|\$exeSrc\b)', [roIgnoreCase]) and not TRegEx.IsMatch(pLines[I], '^\s*#') then  // dl:ok regex-created-in-loop@b27d -- REVIEWED 2026-12-23 LINTSWEEP24: test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
    begin
      var W: string:= '';
      for var J: Integer:= Max(0, I - 8) to Min(High(pLines), I + 5) do
        W:= W + pLines[J] + #10;  // dl:ok concat-in-loop@9bcd -- REVIEWED 2026-12-23 LINTSWEEP24: test code: loop bounded by a handful of fixture lines/files, quadratic cost irrelevant
      if not TRegEx.IsMatch(W, 'dll|Copy-EngineFolder|EngineCompanions', [roIgnoreCase]) then Result:= Result + [I + 1];  // dl:ok regex-created-in-loop@0fb3 -- REVIEWED 2026-12-23 LINTSWEEP24: test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
    end;
end;

procedure TDLT220psfhelpEngineCompanionDllsGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('psfcompdlls');
  try
    var Src: string:= Fx.P('src');
    for var N: string in ['drag-lint.exe', 'drag-lint-config.exe', 'drag_lint_graph.exe', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'sqlite3.dll', 'casts.castlib', 'drag-lint.exe.bak-old'] do
      Put(TPath.Combine(Src, N), 'x');
    Put(TPath.Combine(Src, 'rules\r1.scm'), 'x');

    // [1] what an engine lacks
    var SrcExe: string:= TPath.Combine(Src, 'drag-lint.exe');
    FRec.Add(ID_FULL, Length(TDLBEngine.MissingCompanions(SrcExe)) = 0);
    var Bare: string:= Fx.P('bare');
    Put(TPath.Combine(Bare, 'drag-lint.exe'), 'x');
    var R: string:= string.Join(' ', TDLBEngine.MissingCompanions(TPath.Combine(Bare, 'drag-lint.exe')));
    FRec.Add(ID_ALONE, R <> '');
    FRec.Add(ID_NAMES, R.Contains('tree-sitter') and R.Contains('sqlite3'), R);
    var NoTs: string:= Fx.P('nots');
    for var N: string in ['drag-lint.exe', 'sqlite3.dll'] do
      Put(TPath.Combine(NoTs, N), 'x');
    FRec.Add(ID_NOTS, string.Join(' ', TDLBEngine.MissingCompanions(TPath.Combine(NoTs, 'drag-lint.exe'))) = 'tree-sitter*.dll');
    FRec.Add(ID_NOEXE, Length(TDLBEngine.MissingCompanions(TPath.Combine(Fx.P('nope'), 'drag-lint.exe'))) = 1);

    // [2] the private copy
    FRec.Add(ID_NOCOPY, SameText(TDLBEngine.Hermetic(SrcExe, Fx.P('run0')), SrcExe) and not TDirectory.Exists(Fx.P('run0')));
    Put(TPath.Combine(Src, 'drag-lint.json'), '{"indexes":{"sections":[{"name":"REAL","include":["C:\\real"]}]}}');
    var Exe2: string:= TDLBEngine.Hermetic(SrcExe, Fx.P('run1'));
    var Cp: string:= ExtractFileDir(Exe2);
    FRec.Add(ID_RETURNS, not SameText(Exe2, SrcExe) and TFile.Exists(Exe2), Exe2);
    FRec.Add(ID_COPIES, TFile.Exists(TPath.Combine(Cp, 'tree-sitter.dll')) and TFile.Exists(TPath.Combine(Cp, 'sqlite3.dll')) and TFile.Exists(TPath.Combine(Cp, 'drag-lint-config.exe'))
      and TFile.Exists(TPath.Combine(Cp, 'drag_lint_graph.exe')) and TFile.Exists(TPath.Combine(Cp, 'casts.castlib')));
    FRec.Add(ID_RULES, TFile.Exists(TPath.Combine(Cp, 'rules\r1.scm')));
    FRec.Add(ID_BAK, not TFile.Exists(TPath.Combine(Cp, 'drag-lint.exe.bak-old')));
    FRec.Add(ID_COPYOK, Length(TDLBEngine.MissingCompanions(Exe2)) = 0);
    FRec.Add(ID_NOJSON, not TFile.Exists(TPath.Combine(Cp, 'drag-lint.json')));

    { the real engine, so that a file it cannot start without is missed here and not in the first shard }
    var Home: string:= Fx.P('real');
    TDirectory.CreateDirectory(Home);
    var RealDir: string:= ExtractFileDir(TDLPaths.EngineExe);
    for var F: string in TDirectory.GetFiles(RealDir, '*.dll') do TFile.Copy(F, TPath.Combine(Home, ExtractFileName(F)));
    TFile.Copy(TDLPaths.EngineExe, TPath.Combine(Home, 'drag-lint.exe'));
    Put(TPath.Combine(Home, 'drag-lint.json'), '{}');
    var RealCopy: string:= TDLBEngine.Hermetic(TPath.Combine(Home, 'drag-lint.exe'), Fx.P('run2'));
    var Ran: TDLProcResult:= TDLProcess.Run(RealCopy, ['--version'], Fx.Work);
    FRec.Add(ID_RUNS, RealCopy.StartsWith(Fx.P('run2'), True) and (Ran.ExitCode = 0) and (Ran.Both.Trim <> ''), Format('%s exit %d: %s', [RealCopy, Ran.ExitCode, Ran.Both]));

    // [3] no error box
    var Before: UINT:= SetErrorMode(0);
    TDLBEngine.NoErrorPopup;
    var Mode: UINT:= SetErrorMode(Before);
    FRec.Add(ID_MODE1, (Mode and SEM_FAILCRITICALERRORS) <> 0, 'mode=' + Mode.ToString);
    FRec.Add(ID_MODE2, (Mode and SEM_NOOPENFILEERRORBOX) <> 0, 'mode=' + Mode.ToString);

    // [4] stage-engine refreshes tool exes
    var Fresh: string:= Fx.P('fresh');
    var Dep: string:= Fx.P('deployed');
    for var N: string in ['drag-lint.exe', 'drag-lint-config.exe', 'drag_lint_graph.exe'] do
    begin
      Put(TPath.Combine(Fresh, N), 'NEW');
      Put(TPath.Combine(Dep, N), 'OLD');
    end;
    TFile.SetLastWriteTimeUtc(TPath.Combine(Dep, 'drag-lint-config.exe'), IncDay(Now, -40));  // dl:ok large-magic-number@1148 -- REVIEWED 2026-12-23 LINTSWEEP24: test code: size/timeout literal used once in this check, a named constant adds nothing
    TFile.SetLastWriteTimeUtc(TPath.Combine(Dep, 'drag_lint_graph.exe'), IncDay(Now, 5));
    TFile.SetLastWriteTimeUtc(TPath.Combine(Fresh, 'drag-lint-config.exe'), IncDay(Now, -1));
    TFile.SetLastWriteTimeUtc(TPath.Combine(Fresh, 'drag_lint_graph.exe'), IncDay(Now, -1));
    var Stage: string:= TDLPaths.Repo('build\stage-engine.ps1');
    var S1: TDLProcResult:= PsfRunScript(PsfPwshExe, Stage, ['-FreshExe', TPath.Combine(Fresh, 'drag-lint.exe'), '-Target', TPath.Combine(Dep, 'drag-lint.exe')]);
    FRec.Add(ID_STAGE0, S1.ExitCode = 0, 'code=' + S1.ExitCode.ToString);
    FRec.Add(ID_STAGECFG, TFile.ReadAllText(TPath.Combine(Dep, 'drag-lint-config.exe')) = 'NEW');
    FRec.Add(ID_STAGEKEEP, TFile.ReadAllText(TPath.Combine(Dep, 'drag_lint_graph.exe')) = 'OLD');
    FRec.Add(ID_STAGEEXE, TFile.ReadAllText(TPath.Combine(Dep, 'drag-lint.exe')) = 'NEW');

    var Fake: string:= Fx.P('fakerepo');
    Put(TPath.Combine(Fake, 'build\stage-engine.ps1'), TFile.ReadAllText(Stage));
    Put(TPath.Combine(Fake, 'src\cli\Win64\Debug\drag-lint.exe'), 'NEW');
    Put(TPath.Combine(Fake, 'src\config\Win64\Debug\drag-lint-config.exe'), 'CFGNEW');
    Put(TPath.Combine(Fake, 'dep\drag-lint.exe'), 'OLD');
    Put(TPath.Combine(Fake, 'dep\drag-lint-config.exe'), 'CFGOLD');
    TFile.SetLastWriteTimeUtc(TPath.Combine(Fake, 'dep\drag-lint-config.exe'), IncDay(Now, -40));  // dl:ok large-magic-number@bccd -- REVIEWED 2026-12-23 LINTSWEEP24: test code: size/timeout literal used once in this check, a named constant adds nothing
    PsfRunScript(PsfPwshExe, TPath.Combine(Fake, 'build\stage-engine.ps1'), ['-FreshExe', TPath.Combine(Fake, 'src\cli\Win64\Debug\drag-lint.exe'), '-Target', TPath.Combine(Fake, 'dep\drag-lint.exe')]);
    FRec.Add(ID_STAGEDEF, TFile.ReadAllText(TPath.Combine(Fake, 'dep\drag-lint-config.exe')) = 'CFGNEW');
    var Bt: string:= TFile.ReadAllText(TDLPaths.Repo('build\build_draglint_win64.bat'));
    FRec.Add(ID_BAT, TRegEx.IsMatch(Bt, 'stage-engine\.ps1" -FreshExe "%ROOT%\\src\\cli\\Win64\\Debug\\drag-lint\.exe"', [roIgnoreCase]));
  finally
    Fx.Free;
  end;

  // [5] static scan
  FRec.Add(ID_SCAN1, Length(FindExeAloneCopies(['$x = 1', 'Copy-Item $Exe (Join-Path $eng ''drag-lint.exe'') -Force', '& $eng'])) = 1);
  FRec.Add(ID_SCAN2, Length(FindExeAloneCopies(['Copy-Item $Exe (Join-Path $eng ''drag-lint.exe'') -Force', 'Copy-Item "$d\*.dll" $eng'])) = 0);
  var Offenders: string:= '';
  for var Sub: string in ['tests', 'build', 'tools'] do
  begin
    var Root: string:= TDLPaths.Repo(Sub);
    if not TDirectory.Exists(Root) then Continue;
    for var F: string in TDirectory.GetFiles(Root, '*.ps1', TSearchOption.soAllDirectories) do
      for var Ln: Integer in FindExeAloneCopies(TFile.ReadAllLines(F)) do
        Offenders:= Offenders + F + ':' + Ln.ToString + '; ';
  end;
  FRec.Add(ID_SCAN, Offenders = '', Offenders);

  // [6] wiring
  var Ds: string:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4gs3\DLT.T4gs3.DocsSyncGuard.pas'));
  FRec.Add(ID_DOCSYNC, TRegEx.IsMatch(Ds, 'engine companion DLLs beside -Exe', [roIgnoreCase]));
  var Ex: string:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\parity\docs-sync-exemptions.tsv'));
  FRec.Add(ID_EXEMPT, Ex.Contains(#10 + 'verb' + #9 + 'selftest' + #9));
end;

procedure TDLT220psfhelpEngineCompanionDllsGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psfhelpEngineCompanionDllsGuardTest.CompanionDllsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('CompanionDllsCheck', [ID_FULL, ID_ALONE, ID_NAMES, ID_NOTS, ID_NOEXE, ID_NOCOPY, ID_RETURNS, ID_COPIES, ID_RULES, ID_BAK, ID_COPYOK, ID_NOJSON, ID_RUNS,
    ID_MODE1, ID_MODE2, ID_STAGE0, ID_STAGECFG, ID_STAGEKEEP, ID_STAGEEXE, ID_STAGEDEF, ID_BAT, ID_SCAN1, ID_SCAN2, ID_SCAN, ID_DOCSYNC, ID_EXEMPT]);
  TDUnitX.RegisterTestFixture(TDLT220psfhelpEngineCompanionDllsGuardTest);

end.
