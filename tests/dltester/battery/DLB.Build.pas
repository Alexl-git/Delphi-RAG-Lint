unit DLB.Build;

/// <summary>Builds a DLTester exe and stages it as an engine home; also the batch-file runner every build step of the driver uses.</summary>
/// <remarks>Port of tests\dltester\build_dltester.ps1, gen_dltester_dproj.ps1 and Get-CliDcc64Args (tests\autotest\lib\CliBuildPaths.ps1). A tester
/// links the WHOLE engine: its unit list is generated from the uses clause of src\cli\drag-lint.dpr and its search path is read from
/// drag-lint.dproj, so a unit added to the CLI is in every tester on the next build. Not thread-safe.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>An input of the build is missing or unreadable (exit 2).</summary>
  EDLBBuildInput = class(Exception);

  /// <summary>What the build verb takes.</summary>
  TDLBBuildOptions = record
    /// <summary>Repo root.</summary>
    Repo: string;
    /// <summary>Tester base name.</summary>
    Tester: string;
    /// <summary>Compile every unit again.</summary>
    Rebuild: Boolean;
    /// <summary>Build without EurekaLog (env DL_EUREKALOG=0 does the same).</summary>
    NoEurekaLog: Boolean;
    /// <summary>EurekaLog installation.</summary>
    EurekaLogDir: string;
    /// <summary>The defaults: DLTester1, incremental, with EurekaLog.</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>The options.</returns>
    class function Defaults(const pRepo: string): TDLBBuildOptions; static;
  end;

  /// <summary>Search path and unit scopes of the CLI project.</summary>
  TDLBCliPaths = record
    /// <summary>Absolute folders, in project order.</summary>
    SearchDirs: TArray<string>;
    /// <summary>Unit scope names.</summary>
    Namespaces: TArray<string>;
  end;

  /// <summary>Outcome of a batch step.</summary>
  TDLBStep = record
    /// <summary>Exit code of cmd.exe.</summary>
    ExitCode: Integer;
    /// <summary>stdout file.</summary>
    LogFile: string;
    /// <summary>stdout text.</summary>
    Text: string;
  end;

  /// <summary>The build steps.</summary>
  TDLBBuild = class  // dl:ok high-response@5522 -- REVIEWED 2026-12-24 PSINFRA26: one driver class per battery phase, RTL file and string calls make up the count
  public
    /// <summary>Runs one command after rsvars.bat in pDir, through a generated batch file.</summary>
    /// <param name="pWork">Folder of the batch file and its log.</param>
    /// <param name="pName">Base name of both.</param>
    /// <param name="pDir">Working folder of the command.</param>
    /// <param name="pCmd">The command line.</param>
    /// <returns>Exit code and output; the last output line is BUILD_EXITCODE=n of the command.</returns>
    class function Run(const pWork, pName, pDir, pCmd: string): TDLBStep; static;  // dl:ok primitive-obsession@1c22 -- REVIEWED 2026-12-24 SELFLZ26: parts of one run, named at the parameter
    /// <summary>The command that runs a build script, through the build gate of the machine when there is one.</summary>
    /// <param name="pGate">Value of DL_BUILD_GATE: a PowerShell script with -Exe, -Arguments and -Dir that waits for a free slot; '' = no gate.</param>
    /// <param name="pBat">The script.</param>
    /// <param name="pDir">Its working folder.</param>
    /// <returns>Program, then its arguments.</returns>
    /// <exception cref="EDLBBuildInput">The gate is named and does not exist: building past it would take the slots others wait for.</exception>
    class function CommandOf(const pGate, pBat, pDir: string): TArray<string>; static;
    /// <summary>Reads search path and scopes of a project for Win64, the way MSBuild evaluates them.</summary>
    /// <param name="pDproj">The .dproj.</param>
    /// <returns>The paths; a later property group that ends in $(Prop) goes in front of the earlier value.</returns>
    /// <exception cref="EDLBBuildInput">The project has no search path or no scopes.</exception>
    class function CliPaths(const pDproj: string): TDLBCliPaths; static;
    /// <summary>The engine unit list a tester includes.</summary>
    /// <param name="pDprText">Text of drag-lint.dpr.</param>
    /// <param name="pCliDir">Its folder; every "in" path is made absolute.</param>
    /// <returns>The .inc text.</returns>
    /// <exception cref="EDLBBuildInput">No uses clause, or an entry that cannot be read.</exception>
    /// <remarks>The {$IFDEF DL_EUREKALOG} block at the head of the uses clause is dropped: the tester has its own.</remarks>
    class function EngineUnits(const pDprText, pCliDir: string): string; static;
    /// <summary>The file times of the sources in some folders, as the build remembers them.</summary>
    /// <param name="pDirs">Folders (not their subfolders); a missing one is ignored.</param>
    /// <returns>One line per .pas file, sorted: lower-case path, tab, UTC time in 100 ns ticks.</returns>
    class function SourceTimes(const pDirs: TArray<string>): TArray<string>; static;
    /// <summary>The sources that are OLDER now than they were at the last good build.</summary>
    /// <param name="pBefore">SourceTimes of that build.</param>
    /// <param name="pNow">SourceTimes now.</param>
    /// <returns>Their paths; new and deleted files are not in it.</returns>
    /// <remarks>dcc64 -M compiles a unit only when its source is newer than its .dcu. A source replaced by an older file (a copy that keeps the file
    /// time, a restored backup) was not compiled, and the old exe could pass: a false green. So one such file forces a full build.</remarks>
    class function MovedBack(const pBefore, pNow: TArray<string>): TArray<string>; static;
    /// <summary>Builds and stages a tester.</summary>
    /// <param name="pOpt">Options.</param>
    /// <returns>0 built and staged, 1 compile or post-process failed, 2 an input is missing.</returns>
    class function Build(const pOpt: TDLBBuildOptions): Integer; static;
    /// <summary>Rewrites the search path of tests\dltester\DLTester1.dproj (an index-only project).</summary>
    /// <param name="pRepo">Repo root.</param>
    /// <returns>0.</returns>
    class function GenDproj(const pRepo: string): Integer; static;
  end;

implementation

uses
  System.Classes,
  System.StrUtils,
  System.IOUtils,
  System.Diagnostics,
  System.RegularExpressions,
  System.Generics.Collections,
  Winapi.Windows,
  DLB.Engine,
  DLB.Report,
  DLB.Spawn;

const
  EXIT_OK = 0;
  EXIT_FAILED = 1;
  EXIT_INPUT = 2;
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-24 PSINFRA26: a deliberate developer machine default of the test driver
  EUREKA_DIR = 'C:\Program Files (x86)\Neos Eureka S.r.l\EurekaLog 7';  // dl:ok hardcoded-absolute-path@9929 -- REVIEWED 2026-12-24 PSINFRA26: a deliberate developer machine default of the test driver
  EXIT_MARK = 'BUILD_EXITCODE=';
  GATE_ENV = 'DL_BUILD_GATE';
  ERROR_RX = '\) Error: E\d+|Fatal: F\d+';
  ERRORS_SHOWN = 25;
  MAX_CMD = 32000; { CreateProcess takes 32767 characters }
  MS_PER_SEC = 1000;
  STAMP_COLS = 2;
  BITS_LOW = 32;
  PROP_PATH = 'DCC_UnitSearchPath';
  PROP_NS = 'DCC_Namespace';
  OTHER_PLATFORMS = 'Win32|Linux64|OSX64|OSXARM64|Android|Android64|iOSDevice64|iOSSimARM64';
  EXTRA_DIRS: array[0..6] of string = ('tests\dltester\battery', 'tests\pipemod', 'src\pipemod', 'src\tools\dl-console', 'src\tools\view-host', 'src\delphi-plugin', 'src\tools\data-modules\excel');

function InQuotes(const pText: string): string;
begin
  Result:= '"' + pText + '"';
end;

{ Relative to pBase, both absolute. The absolute list of about 600 area folders is longer than a command line may be. }
function Rel(const pBase, pPath: string): string;
begin
  Result:= ExcludeTrailingPathDelimiter(ExtractRelativePath(IncludeTrailingPathDelimiter(pBase), pPath));
end;

{ The value of pProp in one property group merged with pOld. }
function Merge(const pRaw, pProp: string; const pOld: TArray<string>; const pDir: string): TArray<string>;
begin
  Result:= nil;
  for var Part: string in pRaw.Split([';']) do  // dl:ok multiple-loop-jumps@9e9a -- REVIEWED 2026-12-24 SELFLZ26: line filter: the lines or parts to pass over are skipped one after the other
  begin
    var T: string:= Part.Trim;
    if SameText(T, '$(' + pProp + ')') then
    begin
      for var O: string in pOld do
        if not MatchText(O, Result) then Result:= Result + [O];
      Continue;
    end;
    if (T = '') or T.StartsWith('$(') then Continue;
    if pDir <> '' then T:= TPath.GetFullPath(TPath.Combine(pDir, T));
    if not MatchText(T, Result) then Result:= Result + [T];
  end;
end;

class function TDLBBuildOptions.Defaults(const pRepo: string): TDLBBuildOptions;
begin
  Result:= Default(TDLBBuildOptions);
  Result.Repo:= pRepo;
  Result.Tester:= 'DLTester1';
  Result.EurekaLogDir:= EUREKA_DIR;
end;

class function TDLBBuild.CommandOf(const pGate, pBat, pDir: string): TArray<string>;
begin
  if pGate = '' then Exit(TArray<string>.Create('cmd.exe', '/c', pBat));
  if not TFile.Exists(pGate) then raise EDLBBuildInput.CreateFmt('%s names a build gate that does not exist: %s', [GATE_ENV, pGate]);
  Result:= ['pwsh.exe', '-NoProfile', '-File', pGate, '-Exe', 'cmd.exe', '-Arguments', '/c ' + InQuotes(pBat), '-Dir', pDir];
end;

class function TDLBBuild.Run(const pWork, pName, pDir, pCmd: string): TDLBStep;  // dl:ok data-clump@dc77 -- REVIEWED 2026-12-24 SELFLZ26: the parts of one build step, named at the parameter
begin
  TDirectory.CreateDirectory(pWork);
  var Bat: string:= TPath.Combine(pWork, pName + '.bat');
  Result.LogFile:= TPath.Combine(pWork, pName + '.log');
  TFile.WriteAllText(Bat, string.Join(#13#10, ['@echo off', 'call ' + InQuotes(RSVARS) + ' >NUL', 'cd /d ' + InQuotes(pDir), pCmd,
    'echo ' + EXIT_MARK + '%ERRORLEVEL%', '']), TEncoding.ASCII);
  var Gate: string:= GetEnvironmentVariable(GATE_ENV);
  var Cmd: TArray<string>:= CommandOf(Gate, Bat, pDir);
  var C: TDLBChild:= TDLBChild.Create;
  try
    SetEnvironmentVariable(GATE_ENV, nil); { a build inside the build would wait for a second slot while it holds one }
    C.Start(Cmd[0], Copy(Cmd, 1), pDir, Result.LogFile, Result.LogFile + '.err');
    C.Wait(INFINITE);
    Result.ExitCode:= C.ExitCode;
  finally
    if Gate <> '' then SetEnvironmentVariable(GATE_ENV, PChar(Gate));
    C.Free;
  end;
  Result.Text:= TFile.ReadAllText(Result.LogFile, TEncoding.ANSI);
end;

class function TDLBBuild.CliPaths(const pDproj: string): TDLBCliPaths;
begin
  Result:= Default(TDLBCliPaths);
  for var G: TMatch in TRegEx.Matches(TFile.ReadAllText(pDproj), '(?s)<PropertyGroup(?:\s+Condition="([^"]*)")?\s*>(.*?)</PropertyGroup>') do
  begin
    { Not \b: '_' is a word character, so \bWin32 misses '$(Base_Win32)'. }
    if TRegEx.IsMatch(G.Groups[1].Value, '(?<![A-Za-z0-9])(' + OTHER_PLATFORMS + ')(?![A-Za-z0-9])', [roIgnoreCase]) then Continue;  // dl:ok regex-created-in-loop@8f6a -- REVIEWED 2026-12-24 PSINFRA26: a short log or uses list, once per build; cost is not measurable
    var M: TMatch:= TRegEx.Match(G.Groups[2].Value, '(?s)<' + PROP_PATH + '>(.*?)</');
    if M.Success then Result.SearchDirs:= Merge(M.Groups[1].Value, PROP_PATH, Result.SearchDirs, ExtractFileDir(TPath.GetFullPath(pDproj)));
    M:= TRegEx.Match(G.Groups[2].Value, '(?s)<' + PROP_NS + '>(.*?)</');
    if M.Success then Result.Namespaces:= Merge(M.Groups[1].Value, PROP_NS, Result.Namespaces, '');
  end;
  if (Length(Result.SearchDirs) = 0) or (Length(Result.Namespaces) = 0) then
    raise EDLBBuildInput.CreateFmt('no %s or no %s read from %s', [PROP_PATH, PROP_NS, pDproj]);
end;

class function TDLBBuild.EngineUnits(const pDprText, pCliDir: string): string;
begin
  var M: TMatch:= TRegEx.Match(pDprText, '(?ms)^uses\s*(.*?);\s*$');
  if not M.Success then raise EDLBBuildInput.Create('no uses clause in drag-lint.dpr');
  var Body: string:= TRegEx.Replace(M.Groups[1].Value, '(?s)\{\$IFDEF DL_EUREKALOG\}.*?\{\$ENDIF[^}]*\}', '');
  Body:= TRegEx.Replace(Body, '(?s)\{[^$].*?\}|\(\*.*?\*\)|//[^\r\n]*', '');
  Result:= '{ GENERATED by DLBattery.exe build from src\cli\drag-lint.dpr -- do not edit. }'#13#10;
  for var Entry: string in Body.Split([',']) do
  begin
    var E: string:= Entry.Trim;
    if E = '' then Continue;
    var U: TMatch:= TRegEx.Match(E, '^([A-Za-z_][\w\.]*)(?:\s+in\s+''([^'']+)'')?$');  // dl:ok regex-created-in-loop@af88 -- REVIEWED 2026-12-24 PSINFRA26: a short log or uses list, once per build; cost is not measurable
    if not U.Success then raise EDLBBuildInput.CreateFmt('cannot read the uses entry ''%s'' in drag-lint.dpr', [E]);
    if U.Groups.Count > 2 then
      Result:= Result + Format('  %s in ''%s'','#13#10, [U.Groups[1].Value, TPath.GetFullPath(TPath.Combine(pCliDir, U.Groups[2].Value))])  // dl:ok concat-in-loop@57c4 -- REVIEWED 2026-12-24 PSINFRA26: a few hundred short entries at most, once per run
    else
      Result:= Result + Format('  %s,'#13#10, [U.Groups[1].Value]);  // dl:ok concat-in-loop@de6a -- REVIEWED 2026-12-24 PSINFRA26: a few hundred short entries at most, once per run
  end;
end;

function FailBuild(const pWhy: string): Integer;
begin
  TDLBReport.Say('BUILD FAILED: ' + pWhy);
  Result:= EXIT_FAILED;
end;

{ ecc32 writes the EurekaLog options into the exe; an exe without them is deleted, so nothing runs it. }
function PostProcess(const pOpt: TDLBBuildOptions; const pHere, pOut, pExe: string): Integer;
begin
  Result:= EXIT_OK;
  var Log: string:= TPath.Combine(pOut, 'ecc32_' + pOpt.Tester + '.log');
  var C: TDLBChild:= TDLBChild.Create;
  try
    C.Start(TPath.Combine(pOpt.EurekaLogDir, 'Bin64\ecc32.exe'), ['--el_alter_exe=' + TPath.Combine(pHere, pOpt.Tester + '.dproj') + ';' + pExe,
      '--el_buildconfig=Debug', '--el_platform=Win64'], pOut, Log, Log + '.err');
    C.Wait(INFINITE);
    if (C.ExitCode = 0) and TDLBEngine.HasEurekaLogOptions(pExe) then Exit;
  finally
    C.Free;
  end;
  TFile.Delete(pExe);
  Result:= FailBuild('EurekaLog post-process (log ' + Log + '); exe deleted');
end;

{ The dedicated stub engine (tests\tools\stub-engine): tests that need "an engine that fails" copy it. }
function BuildStub(const pRepo, pOut: string): Integer;
begin
  Result:= EXIT_OK;
  var S: TDLBStep:= TDLBBuild.Run(pOut, 'build_stub', pOut, Format('dcc64 -NU"%s" -E"%s" "%s"',
    [TPath.Combine(pOut, 'dcu-stub'), pOut, TPath.Combine(pRepo, 'tests\tools\stub-engine\StubEngine.dpr')]));
  if not S.Text.Contains(EXIT_MARK + '0') then Exit(FailBuild('stub-engine (log ' + S.LogFile + ')'));
  var Target: string:= TPath.Combine(pOut, 'stub-engine.exe');
  if TFile.Exists(Target) then TFile.Delete(Target);  // dl:ok stat-gated-destructive@549e -- REVIEWED 2026-12-24 PSINFRA26: scratch or build output of this run; a false stat only leaves a file that the next run replaces
  TFile.Move(TPath.Combine(pOut, 'StubEngine.exe'), Target);
end;

{ UTC write time in 100 ns ticks, as the file system holds it. }
function FileTicks(const pFile: string): Int64;
begin
  var D: TWin32FileAttributeData;
  if not GetFileAttributesEx(PChar(pFile), GetFileExInfoStandard, @D) then RaiseLastOSError;
  Result:= Int64(D.ftLastWriteTime.dwHighDateTime) shl BITS_LOW or D.ftLastWriteTime.dwLowDateTime;
end;

class function TDLBBuild.SourceTimes(const pDirs: TArray<string>): TArray<string>;
begin
  var Lines: TStringList:= TStringList.Create(dupIgnore, True, True);
  try
    Lines.UseLocale:= False;
    for var D: string in pDirs do
      if TDirectory.Exists(D) then
        for var F: string in TDirectory.GetFiles(D, '*.pas') do Lines.Add(TPath.GetFullPath(F).ToLower + #9 + FileTicks(F).ToString);
    Result:= Lines.ToStringArray;
  finally
    Lines.Free;
  end;
end;

class function TDLBBuild.MovedBack(const pBefore, pNow: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var Old: TDictionary<string, Int64>:= TDictionary<string, Int64>.Create;
  try
    for var L: string in pBefore do
    begin
      var C: TArray<string>:= L.Split([#9]);
      if Length(C) = STAMP_COLS then Old.AddOrSetValue(C[0], StrToInt64Def(C[1], 0));
    end;
    for var L: string in pNow do
    begin
      var C: TArray<string>:= L.Split([#9]);
      var T: Int64;
      if Old.TryGetValue(C[0], T) and (C[1].ToInt64 < T) then Result:= Result + [C[0]];
    end;
  finally
    Old.Free;
  end;
end;

{ The unit search path of a tester, absolute. }
function UnitDirs(const pRepo, pHere: string; const pCli: TDLBCliPaths): TArray<string>;
begin
  Result:= [TPath.Combine(pHere, 'common')];
  Result:= Result + TDirectory.GetDirectories(TPath.Combine(pHere, 'areas'));
  for var D: string in EXTRA_DIRS do Result:= Result + [TPath.Combine(pRepo, D)];
  Result:= Result + pCli.SearchDirs;
end;

{ The dcc64 command line of a tester. }
function CompilerLine(const pOpt: TDLBBuildOptions; const pHere, pOut, pDcu: string; pUseEl: Boolean; const pDirs, pNamespaces: TArray<string>): string;  // dl:ok boolean-flag-parameter@eb36 -- REVIEWED 2026-12-24 SELFLZ26: a fact of the one caller (interactive shard, killed shard, EurekaLog, keep the exe, strict), not a mode of the code
begin
  var Dirs: TArray<string>:= Copy(pDirs);
  for var I: Integer:= 0 to High(Dirs) do Dirs[I]:= Rel(pHere, Dirs[I]);
  var Eureka: string:= '';
  if pUseEl then
    Eureka:= '-DEurekaLog -DEUREKALOG -DEUREKALOG_VER7 -GD -U' + InQuotes(TPath.Combine(pOpt.EurekaLogDir, 'Lib\Win64\Release\Studio37'));
  Result:= Format('dcc64 %s %s -CC -DDEBUG -$D+ -$L+ -V -VN -U"%s" -NS"%s" -I"%s" -E"%s" -N0"%s" %s.dpr', [if pOpt.Rebuild then '-B' else '-M',
    Eureka, string.Join(';', Dirs), string.Join(';', pNamespaces), pOut, pOut, pDcu, pOpt.Tester]);
end;
class function TDLBBuild.Build(const pOpt: TDLBBuildOptions): Integer;
begin
  var Here: string:= TPath.Combine(pOpt.Repo, 'tests\dltester');
  var CliDpr: string:= TPath.Combine(pOpt.Repo, 'src\cli\drag-lint.dpr');
  var OutDir: string:= TPath.Combine(Here, 'Win64\Debug');
  var UseEl: Boolean:= not pOpt.NoEurekaLog and (GetEnvironmentVariable('DL_EUREKALOG') <> '0');
  var Needed: TArray<string>:= [TPath.Combine(Here, pOpt.Tester + '.dpr'), CliDpr, RSVARS];
  if UseEl then Needed:= Needed + [TPath.Combine(pOpt.EurekaLogDir, 'Bin64\ecc32.exe')];
  for var F: string in Needed do
    if not TFile.Exists(F) then
    begin
      TDLBReport.Say('FATAL: missing ' + F + (if F.EndsWith('ecc32.exe') then ' (use --no-eurekalog)' else ''));
      Exit(EXIT_INPUT);
    end;
  TDirectory.CreateDirectory(OutDir);
  TFile.WriteAllText(TPath.Combine(OutDir, 'DLTester.EngineUnits.inc'), EngineUnits(TFile.ReadAllText(CliDpr), ExtractFileDir(CliDpr)), TEncoding.ASCII);
  var Cli: TDLBCliPaths:= CliPaths(TPath.Combine(pOpt.Repo, 'src\cli\drag-lint.dproj'));
  var Dirs: TArray<string>:= UnitDirs(pOpt.Repo, Here, Cli);
  var Dcu: string:= TPath.Combine(OutDir, 'dcu-' + pOpt.Tester + (if UseEl then '-el' else ''));
  TDirectory.CreateDirectory(Dcu);
  var Stamp: string:= TPath.Combine(Dcu, 'sources.tsv');
  var Times: TArray<string>:= SourceTimes(Dirs); { before the compiler reads them: an edit during the build is newer than this }
  var Opt: TDLBBuildOptions:= pOpt;
  if not Opt.Rebuild and TFile.Exists(Stamp) then
  begin
    var Back: TArray<string>:= MovedBack(TFile.ReadAllLines(Stamp), Times);
    Opt.Rebuild:= Length(Back) > 0;
    if Opt.Rebuild then TDLBReport.Say(Format('full rebuild: %d source file(s) are older than at the last build, e.g. %s', [Length(Back), Back[0]]));
  end;
  var Cmd: string:= CompilerLine(Opt, Here, OutDir, Dcu, UseEl, Dirs, Cli.Namespaces);
  if Length(Cmd) >= MAX_CMD then Exit(FailBuild(Format('the dcc64 command line is %d characters long (limit %d)', [Length(Cmd), MAX_CMD])));
  var Sw: TStopwatch:= TStopwatch.StartNew;
  var S: TDLBStep:= Run(OutDir, 'build_' + pOpt.Tester, Here, Cmd);
  if not S.Text.Contains(EXIT_MARK + '0') or TRegEx.IsMatch(S.Text, ERROR_RX) then
  begin
    Result:= FailBuild(Format('%s (log %s)', [pOpt.Tester, S.LogFile]));
    var Shown: Integer:= 0;
    for var L: string in S.Text.Split([#10]) do
      if (Shown < ERRORS_SHOWN) and TRegEx.IsMatch(L, ERROR_RX) then  // dl:ok regex-created-in-loop@5644 -- REVIEWED 2026-12-24 PSINFRA26: a short log or uses list, once per build; cost is not measurable
      begin
        TDLBReport.Say('  ' + L.TrimRight);
        Inc(Shown);
      end;
    Exit;
  end;
  TFile.WriteAllLines(Stamp, Times, TEncoding.UTF8);
  var Exe: string:= TPath.Combine(OutDir, pOpt.Tester + '.exe');
  if UseEl then
  begin
    Result:= PostProcess(pOpt, Here, OutDir, Exe);
    if Result <> EXIT_OK then Exit;
  end;
  Result:= BuildStub(pOpt.Repo, OutDir);
  if Result <> EXIT_OK then Exit;
  TDLBEngine.StageCompanions(pOpt.Repo, OutDir);
  var Stray: string:= TPath.Combine(OutDir, 'drag-lint.json');
  if TFile.Exists(Stray) then TFile.Delete(Stray); { a tester run is hermetic: no machine manifest beside it }  // dl:ok stat-gated-destructive@7dd6 -- REVIEWED 2026-12-24 PSINFRA26: scratch or build output of this run; a false stat only leaves a file that the next run replaces
  TDLBReport.Say(Format('DLTESTER_BUILD seconds=%s exe=%s', [TDLBReport.N1(Sw.ElapsedMilliseconds / MS_PER_SEC), Exe]));
end;

{ Every folder below pDir that holds a .pas file, a level before the levels under it; fixtures and backups are left out. }
procedure AddSourceDirs(const pDir: string; pInto: TStrings);
begin
  var Subs: TArray<string>:= TDirectory.GetDirectories(pDir);
  for var D: string in Subs do
    if not MatchText(ExtractFileName(D), ['fixtures', 'backup']) and (Length(TDirectory.GetFiles(D, '*.pas')) > 0) then pInto.Add(D);
  for var D: string in Subs do
    if not MatchText(ExtractFileName(D), ['fixtures', 'backup']) then AddSourceDirs(D, pInto);
end;

class function TDLBBuild.GenDproj(const pRepo: string): Integer;
begin
  Result:= EXIT_OK;
  var Here: string:= TPath.Combine(pRepo, 'tests\dltester');
  var Dirs: TStringList:= TStringList.Create;
  try
    Dirs.Add(TPath.Combine(Here, 'common'));
    Dirs.Add(TPath.Combine(Here, 'battery'));
    Dirs.AddStrings(TDirectory.GetDirectories(TPath.Combine(Here, 'areas')));
    Dirs.AddStrings(CliPaths(TPath.Combine(pRepo, 'src\cli\drag-lint.dproj')).SearchDirs);
    AddSourceDirs(TPath.Combine(pRepo, 'src'), Dirs);
    Dirs.Add(TPath.Combine(pRepo, 'src\cli'));
    Dirs.Add(TPath.Combine(pRepo, 'tests\pipemod'));
    for var I: Integer:= 0 to Dirs.Count - 1 do Dirs[I]:= Rel(Here, Dirs[I]);
    var Target: string:= TPath.Combine(Here, 'DLTester1.dproj');
    var Text: string:= TFile.ReadAllText(Target);
    var Keep: string:= '$(' + PROP_PATH + ')</' + PROP_PATH + '>';
    var P: Integer:= Text.IndexOf('<' + PROP_PATH + '>');
    var E: Integer:= Text.IndexOf(Keep);
    if (P < 0) or (E < P) then raise EDLBBuildInput.Create('no search path to replace in ' + Target);
    TFile.WriteAllText(Target, Text.Substring(0, P) + '<' + PROP_PATH + '>' + string.Join(';', Dirs.ToStringArray) + ';$(BDS)\source\DunitX;' +
      Text.Substring(E), TEncoding.ASCII);
    TDLBReport.Say(Format('gen-dproj: %d folders written to %s', [Dirs.Count, Target]));
  finally
    Dirs.Free;
  end;
end;

end.
