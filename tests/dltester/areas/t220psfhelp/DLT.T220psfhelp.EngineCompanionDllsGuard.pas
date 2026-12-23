unit DLT.T220psfhelp.EngineCompanionDllsGuard;

/// <summary>Twin of run_engine_companion_dlls_guard.ps1 (LENG v158): pins tests\autotest\lib\EngineCompanions.ps1 (Test-/Assert-EngineCompanions, Copy-EngineFolder, Set-NoErrorPopup) and build\stage-engine.ps1.</summary>
/// <remarks>Runner checks -> tests, 1:1 (40). Synthetic engine folders are built natively in a scratch folder (never launched); the helper functions run in
/// pwsh children (owner ruling 2026-12-21, PWSH-SPAWN-ALLOWED.txt: the helpers stay PowerShell) and the twin judges their output, exit code and the
/// folders afterwards. The static scan (Find-ExeAloneCopies over tests, build, tools) is ported to Delphi; its allow list is empty because the two
/// scripts it used to name are gone. Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_engine_companion_dlls_guard.ps1 twin.</summary>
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
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.Math,
  System.Types,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Process,
  DLT.Paths,
  DLT.T220psfhelp.Common;

const
  IDS: array[0..40] of string = (
    'full folder passes',
    'exe alone FAILS (positive control)',
    'message names tree-sitter and sqlite3',
    'full copy minus tree-sitter DLLs FAILS (positive control)',
    'missing exe FAILS',
    'no -RequireConfig: folder without drag-lint.json still passes (old behaviour kept)',
    '-RequireConfig: folder without drag-lint.json FAILS (positive control)',
    '-RequireConfig: folder with drag-lint.json passes',
    'Assert-EngineCompanions -RequireConfig: exits non-zero without the config',
    'exe alone: exit non-zero, loud, does not continue',
    'no tree-sitter: exit non-zero, loud, does not continue',
    'full copy: exit 0 and continues',
    'returns the copied exe path',
    'copies DLLs, tool exes, castlib',
    'copies rules\',
    'skips *.bak*',
    'copy passes the companion check',
    'M5 default copy runs',
    'M5 default copy has NO drag-lint.json (the planted manifest stays behind)',
    'M5 ... and still has the exe + companions',
    'M5 positive control: -IncludeManifest <a manifest the caller wrote> puts THAT file beside the copy',
    'M5 -IncludeManifest naming the SOURCE folder''s own drag-lint.json is refused',
    'M5 -IncludeManifest naming a third_party\dll-win*\drag-lint.json is refused',
    'SEM_FAILCRITICALERRORS set',
    'SEM_NOOPENFILEERRORBOX set',
    'stage-engine exit 0',
    'stale drag-lint-config.exe refreshed',
    'newer deployed drag_lint_graph.exe NOT downgraded',
    'drag-lint.exe itself staged',
    'stale drag-lint-config.exe refreshed from src\config\Win64\<Config> by default (no -ToolsSourceDir)',
    'build_draglint_win64.bat stages the engine through stage-engine.ps1 (tool refresh rides on it)',
    'scanner flags a synthetic exe-alone copy (positive control)',
    'scanner accepts exe + dll copy',
    'no script copies drag-lint.exe without DLLs',
    'prepare_battery asserts companions + has -KeepDeployedExe',
    'run_docs_sync_guard validates -Exe companions',
    'lib\HermeticEngine.ps1 switches on no-popup mode',
    'lib\DefaultEngineExe.ps1 switches on no-popup mode',
    'lib\FreshEngineExe.ps1 switches on no-popup mode',
    'lib\EngineCompanions.ps1 switches on no-popup mode',
    'docs-sync exemptions TSV is present (control: fails when its verb rows are missing)');

function CheckIds: TArray<string>;
begin
  Result:= nil;
  for var I: Integer:= 0 to 40 do  // dl:ok large-magic-number@294a -- REVIEWED 2026-12-23 LINTSWEEP24: test code: size/timeout literal used once in this check, a named constant adds nothing
    Result:= Result + [IDS[I]];
end;

procedure Put(const pPath, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFilePath(pPath));
  TFile.WriteAllText(pPath, pText, TEncoding.ASCII);
end;

var
  GLib: string;

function Lib(const pCall: string): TDLProcResult;
begin
  Result:= PsfRunCommand('. ' + PsfQ(GLib) + '; ' + pCall);
end;

function TestCall(const pExe: string; const pExtra: string = ''): string;
begin
  Result:= Lib('$r = Test-EngineCompanions -Exe ' + PsfQ(pExe) + ' ' + pExtra + '; "OK=$($r.Ok);MSG=$($r.Message)"').Both;
end;

function CopyCall(const pSrc, pDst: string; const pExtra: string = ''): string;
begin
  Result:= Lib('$ErrorActionPreference = ''Stop''; try { $p = Copy-EngineFolder -Source ' + PsfQ(pSrc) + ' -Dest ' + PsfQ(pDst) + ' ' + pExtra
    + '; "COPIED=$p" } catch { "THREW: " + $_.Exception.Message }').Both;
end;

function ReturnedPath(const pOut: string): string;
begin
  var M: TMatch:= TRegEx.Match(pOut, 'COPIED=([^\r\n]*)');
  Result:= (if M.Success then Trim(M.Groups[1].Value) else '');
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
  GLib:= TDLPaths.Repo('tests\autotest\lib\EngineCompanions.ps1');
  var Fx: TC4Fx:= TC4Fx.Create('psfcompdlls');
  try
    var Src: string:= Fx.P('src');
    for var N: string in ['drag-lint.exe', 'drag-lint-config.exe', 'drag_lint_graph.exe', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'sqlite3.dll', 'casts.castlib', 'drag-lint.exe.bak-old'] do
      Put(TPath.Combine(Src, N), 'x');
    Put(TPath.Combine(Src, 'rules\r1.scm'), 'x');

    // [1] Test-EngineCompanions
    FRec.Add(IDS[0], TestCall(TPath.Combine(Src, 'drag-lint.exe')).Contains('OK=True'));
    var Bare: string:= Fx.P('bare');
    Put(TPath.Combine(Bare, 'drag-lint.exe'), 'x');
    var R: string:= TestCall(TPath.Combine(Bare, 'drag-lint.exe'));
    FRec.Add(IDS[1], R.Contains('OK=False'), R);
    FRec.Add(IDS[2], R.Contains('tree-sitter') and R.Contains('sqlite3'), R);
    var NoTs: string:= Fx.P('nots');
    CopyCall(Src, NoTs);
    for var F: string in TDirectory.GetFiles(NoTs, 'tree-sitter*.dll') do
      TFile.Delete(F);
    FRec.Add(IDS[3], TestCall(TPath.Combine(NoTs, 'drag-lint.exe')).Contains('OK=False'));
    FRec.Add(IDS[4], TestCall(TPath.Combine(Fx.P('nope'), 'drag-lint.exe')).Contains('OK=False'));
    var NoCfg: string:= Fx.P('nocfg');
    CopyCall(Src, NoCfg);
    FRec.Add(IDS[5], TestCall(TPath.Combine(NoCfg, 'drag-lint.exe')).Contains('OK=True'));
    var Rc: string:= TestCall(TPath.Combine(NoCfg, 'drag-lint.exe'), '-RequireConfig');
    FRec.Add(IDS[6], Rc.Contains('OK=False') and Rc.Contains('drag-lint.json'), Rc);
    var OwnCfg: string:= Fx.P('own-drag-lint.json');
    Put(OwnCfg, '{}');
    var WithCfg: string:= Fx.P('withcfg');
    CopyCall(Src, WithCfg, '-IncludeManifest ' + PsfQ(OwnCfg));
    FRec.Add(IDS[7], TestCall(TPath.Combine(WithCfg, 'drag-lint.exe'), '-RequireConfig').Contains('OK=True'));
    var A2: TDLProcResult:= Lib('Assert-EngineCompanions -Exe ' + PsfQ(TPath.Combine(NoCfg, 'drag-lint.exe')) + ' -RequireConfig; ''REACHED''');
    FRec.Add(IDS[8], (A2.ExitCode <> 0) and not A2.Both.Contains('REACHED') and A2.Both.Contains('drag-lint.json'), 'code=' + A2.ExitCode.ToString + ' ' + A2.Both);

    // [2] Assert-EngineCompanions exit code
    var Cases: array[0..2] of record Dir, Id: string; Zero: Boolean; end;
    Cases[0].Dir:= Bare;  Cases[0].Id:= IDS[9];  Cases[0].Zero:= False;
    Cases[1].Dir:= NoTs;  Cases[1].Id:= IDS[10]; Cases[1].Zero:= False;
    Cases[2].Dir:= Src;   Cases[2].Id:= IDS[11]; Cases[2].Zero:= True;
    for var C in Cases do
    begin
      var A: TDLProcResult:= Lib('Assert-EngineCompanions -Exe ' + PsfQ(TPath.Combine(C.Dir, 'drag-lint.exe')) + '; ''REACHED''');
      if C.Zero then FRec.Add(C.Id, (A.ExitCode = 0) and A.Both.Contains('REACHED'), A.Both)
      else FRec.Add(C.Id, (A.ExitCode <> 0) and A.Both.Contains('COMPANIONS MISSING') and not A.Both.Contains('REACHED'), 'code=' + A.ExitCode.ToString + ' ' + A.Both);
    end;

    // [3] Copy-EngineFolder
    var Cp: string:= Fx.P('cp');
    var Exe2: string:= ReturnedPath(CopyCall(Src, Cp));
    FRec.Add(IDS[12], (Exe2 <> '') and TFile.Exists(Exe2), Exe2);
    FRec.Add(IDS[13], TFile.Exists(TPath.Combine(Cp, 'tree-sitter.dll')) and TFile.Exists(TPath.Combine(Cp, 'sqlite3.dll')) and TFile.Exists(TPath.Combine(Cp, 'drag-lint-config.exe'))
      and TFile.Exists(TPath.Combine(Cp, 'drag_lint_graph.exe')) and TFile.Exists(TPath.Combine(Cp, 'casts.castlib')));
    FRec.Add(IDS[14], TFile.Exists(TPath.Combine(Cp, 'rules\r1.scm')));
    FRec.Add(IDS[15], not TFile.Exists(TPath.Combine(Cp, 'drag-lint.exe.bak-old')));
    FRec.Add(IDS[16], TestCall(Exe2).Contains('OK=True'));

    // [3b] M5: the source manifest never travels
    var Planted: string:= Fx.P('planted');
    for var N: string in ['drag-lint.exe', 'tree-sitter.dll', 'sqlite3.dll'] do
      Put(TPath.Combine(Planted, N), 'x');
    Put(TPath.Combine(Planted, 'drag-lint.json'), '{"indexes":{"sections":[{"name":"REAL","include":["C:\\real"]}]}}');
    var M5: string:= Fx.P('m5-default');
    var O5: string:= CopyCall(Planted, M5);
    FRec.Add(IDS[17], O5.Contains('COPIED='), O5);
    FRec.Add(IDS[18], not TFile.Exists(TPath.Combine(M5, 'drag-lint.json')));
    FRec.Add(IDS[19], TFile.Exists(TPath.Combine(M5, 'drag-lint.exe')) and TFile.Exists(TPath.Combine(M5, 'sqlite3.dll')));
    var Mine: string:= Fx.P('lane-manifest.json');
    Put(Mine, '{"indexes":{"sections":[]}}');
    var M5b: string:= Fx.P('m5-include');
    var Ob: string:= CopyCall(Planted, M5b, '-IncludeManifest ' + PsfQ(Mine));
    var Got: string:= (if TFile.Exists(TPath.Combine(M5b, 'drag-lint.json')) then TFile.ReadAllText(TPath.Combine(M5b, 'drag-lint.json')) else '<none>');
    FRec.Add(IDS[20], Ob.Contains('COPIED=') and (Got = '{"indexes":{"sections":[]}}'), Ob + ' got=' + Got);
    FRec.Add(IDS[21], CopyCall(Planted, Fx.P('m5-self'), '-IncludeManifest ' + PsfQ(TPath.Combine(Planted, 'drag-lint.json'))).Contains('THREW'));
    var FakeDep: string:= Fx.P('x\third_party\dll-win64');
    Put(TPath.Combine(FakeDep, 'drag-lint.json'), '{}');
    FRec.Add(IDS[22], CopyCall(Planted, Fx.P('m5-dep'), '-IncludeManifest ' + PsfQ(TPath.Combine(FakeDep, 'drag-lint.json'))).Contains('THREW'));

    // [4] Set-NoErrorPopup
    var Mode: Int64:= -1;
    var MM: TMatch:= TRegEx.Match(Lib('"MODE=$(Set-NoErrorPopup)"').Both, 'MODE=(\d+)');
    if MM.Success then Mode:= StrToInt64Def(MM.Groups[1].Value, -1);
    FRec.Add(IDS[23], (Mode >= 0) and ((Mode and $1) <> 0), 'mode=' + Mode.ToString);
    FRec.Add(IDS[24], (Mode >= 0) and ((Mode and $8000) <> 0), 'mode=' + Mode.ToString);

    // [5] stage-engine refreshes tool exes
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
    FRec.Add(IDS[25], S1.ExitCode = 0, 'code=' + S1.ExitCode.ToString);
    FRec.Add(IDS[26], TFile.ReadAllText(TPath.Combine(Dep, 'drag-lint-config.exe')) = 'NEW');
    FRec.Add(IDS[27], TFile.ReadAllText(TPath.Combine(Dep, 'drag_lint_graph.exe')) = 'OLD');
    FRec.Add(IDS[28], TFile.ReadAllText(TPath.Combine(Dep, 'drag-lint.exe')) = 'NEW');

    var Fake: string:= Fx.P('fakerepo');
    Put(TPath.Combine(Fake, 'build\stage-engine.ps1'), TFile.ReadAllText(Stage));
    Put(TPath.Combine(Fake, 'src\cli\Win64\Debug\drag-lint.exe'), 'NEW');
    Put(TPath.Combine(Fake, 'src\config\Win64\Debug\drag-lint-config.exe'), 'CFGNEW');
    Put(TPath.Combine(Fake, 'dep\drag-lint.exe'), 'OLD');
    Put(TPath.Combine(Fake, 'dep\drag-lint-config.exe'), 'CFGOLD');
    TFile.SetLastWriteTimeUtc(TPath.Combine(Fake, 'dep\drag-lint-config.exe'), IncDay(Now, -40));  // dl:ok large-magic-number@bccd -- REVIEWED 2026-12-23 LINTSWEEP24: test code: size/timeout literal used once in this check, a named constant adds nothing
    PsfRunScript(PsfPwshExe, TPath.Combine(Fake, 'build\stage-engine.ps1'), ['-FreshExe', TPath.Combine(Fake, 'src\cli\Win64\Debug\drag-lint.exe'), '-Target', TPath.Combine(Fake, 'dep\drag-lint.exe')]);
    FRec.Add(IDS[29], TFile.ReadAllText(TPath.Combine(Fake, 'dep\drag-lint-config.exe')) = 'CFGNEW');
    var Bt: string:= TFile.ReadAllText(TDLPaths.Repo('build\build_draglint_win64.bat'));
    FRec.Add(IDS[30], TRegEx.IsMatch(Bt, 'stage-engine\.ps1" -FreshExe "%ROOT%\\src\\cli\\Win64\\Debug\\drag-lint\.exe"', [roIgnoreCase]));
  finally
    Fx.Free;
  end;

  // [6] static scan
  FRec.Add(IDS[31], Length(FindExeAloneCopies(['$x = 1', 'Copy-Item $Exe (Join-Path $eng ''drag-lint.exe'') -Force', '& $eng'])) = 1);
  FRec.Add(IDS[32], Length(FindExeAloneCopies(['Copy-Item $Exe (Join-Path $eng ''drag-lint.exe'') -Force', 'Copy-Item "$d\*.dll" $eng'])) = 0);
  var Offenders: string:= '';
  for var Sub: string in ['tests', 'build', 'tools'] do
  begin
    var Root: string:= TDLPaths.Repo(Sub);
    if not TDirectory.Exists(Root) then Continue;
    for var F: string in TDirectory.GetFiles(Root, '*.ps1', TSearchOption.soAllDirectories) do
      for var Ln: Integer in FindExeAloneCopies(TFile.ReadAllLines(F)) do
        Offenders:= Offenders + F + ':' + Ln.ToString + '; ';
  end;
  FRec.Add(IDS[33], Offenders = '', Offenders);

  // [7] wiring
  var Pb: string:= TFile.ReadAllText(TDLPaths.Repo('tests\autotest\prepare_battery.ps1'));
  FRec.Add(IDS[34], TRegEx.IsMatch(Pb, 'Assert-EngineCompanions', [roIgnoreCase]) and TRegEx.IsMatch(Pb, 'KeepDeployedExe', [roIgnoreCase]));
  var Ds: string:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\areas\t4gs3\DLT.T4gs3.DocsSyncGuard.pas'));
  FRec.Add(IDS[35], TRegEx.IsMatch(Ds, 'engine companion DLLs beside -Exe', [roIgnoreCase]));
  var Ex: string:= TFile.ReadAllText(TDLPaths.Repo('tests\dltester\parity\docs-sync-exemptions.tsv'));
  FRec.Add(IDS[40], Ex.Contains(#10 + 'verb' + #9 + 'selftest' + #9));
  var Hs: TArray<string>:= ['HermeticEngine', 'DefaultEngineExe', 'FreshEngineExe', 'EngineCompanions'];
  for var K: Integer:= 0 to 3 do
    FRec.Add(IDS[36 + K], TRegEx.IsMatch(TFile.ReadAllText(TDLPaths.Repo('tests\autotest\lib\' + Hs[K] + '.ps1')), 'Set-NoErrorPopup', [roIgnoreCase]));  // dl:ok regex-created-in-loop@a0f5 -- REVIEWED 2026-12-23 LINTSWEEP24: test code: loop bounded by a few fixture files, regex compile cost irrelevant to the check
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
  TC4Registry.Add('CompanionDllsCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT220psfhelpEngineCompanionDllsGuardTest);

end.
