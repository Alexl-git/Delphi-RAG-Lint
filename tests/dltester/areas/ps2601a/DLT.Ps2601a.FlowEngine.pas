unit DLT.Ps2601a.FlowEngine;

/// <summary>Twin of run_flowengine_tests.ps1: the flow-engine unit tests (CFG builder, data-flow solver, the lattices, boundary liveness) of tests\flowengine\FlowEngineTests.dpr are built with a bare dcc64 and run; every PASS / FAIL line of that program is one check here.</summary>
/// <remarks>61 program checks plus the runner's two gates (the build, the exit code): 63 tests. The program parses real .pas text through tree-sitter, so the tree-sitter DLLs of third_party\dll-win64 are copied beside the scratch exe (the runner put that folder on PATH). The unit search path is read from src\cli\drag-lint.dproj plus every src\lint\ version folder: the runner's fixed list went stale in 2.2 and the build failed with F2613. A program check that is not listed here turns the exit-code gate red, a listed check the program no longer prints is red as "never ran". Exe and DCUs go to a scratch folder. Category ps2601a.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_flowengine_tests.ps1 twin.</summary>
  [TestFixture]  // dl:ok middle-man@4238 -- REVIEWED 2026-12-23 PS26-01A: DUnitX fixture shape: the runner calls SetupFixture, TearDownFixture and the provider test by RTTI, the recorder holds the verdicts
  [Category('ps2601a')]
  TDLPs2601aFlowEngineTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Builds and runs FlowEngineTests once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per check of the program, plus the runner's build and exit-code gates.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FlowEngineCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.T2c4.Common,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  METHOD_NAME = 'T1FlowEngineCheck';
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-23 PS26-01A: the RAD Studio 37.0 install path is fixed on every build box (as in delphi-build)
  NAMESPACES = 'System;Xml;Data;Datasnap;Web;Soap;Winapi;System.Win';
  ID_BUILD = 'FlowEngineTests.dpr builds (dcc64 Win64)';
  ID_EXIT = 'FlowEngineTests.exe exits 0 and prints only listed checks';
  PASS_MARK = 'PASS  ';
  FAIL_MARK = 'FAIL  ';

/// <summary>The -U list, relative to src\cli: the CLI project's own search path plus every folder under src\lint.</summary>
/// <returns>The folders as absolute paths joined with ;.</returns>
function UnitSearchPath: string;
begin
  var CliDir: string:= TDLPaths.Repo('src\cli');
  var Dproj: string:= TFile.ReadAllText(TPath.Combine(CliDir, 'drag-lint.dproj'));
  var Dirs: TArray<string>:= TDirectory.GetDirectories(TDLPaths.Repo('src\lint'));
  for var Dir: string in TRegEx.Match(Dproj, '<DCC_UnitSearchPath>(.*?)</DCC_UnitSearchPath>').Groups[1].Value.Split([';']) do
    if Dir.StartsWith('..') then
      Dirs:= Dirs + [TPath.GetFullPath(TPath.Combine(CliDir, Dir))];
  Result:= string.Join(';', Dirs);
end;

/// <summary>Builds FlowEngineTests.dpr into pOutDir.</summary>
/// <param name="pOutDir">Scratch output folder (exe and DCUs).</param>
/// <returns>The build log text, ending in BUILD_EXITCODE=n.</returns>
function BuildProgram(const pOutDir: string): string;
begin
  var Bat: string:= TPath.Combine(pOutDir, 'build_flow.bat');
  // -U goes through a response file: absolute folders would pass the cmd.exe line limit in a deep worktree
  var Cfg: string:= TPath.Combine(pOutDir, 'flow.rsp');
  TDLWorkDir.WriteAsciiCrlf(Cfg, '-U"' + UnitSearchPath + '"'#13#10);
  TDLWorkDir.WriteAsciiCrlf(Bat, '@echo off'#13#10'call "' + RSVARS + '"'#13#10'cd /d "' + TDLPaths.Repo('tests\flowengine') + '"'#13#10 +
    'dcc64 -B -NU"' + pOutDir + '" -NS' + NAMESPACES + ' @"' + Cfg + '" -E"' + pOutDir + '" FlowEngineTests.dpr'#13#10 +
    'echo BUILD_EXITCODE=%ERRORLEVEL%'#13#10);
  Result:= TDLProcess.Run('cmd.exe', ['/c', Bat], pOutDir).Both;
end;

/// <summary>The error lines of a build log (the runner's pattern).</summary>
/// <param name="pLog">The build log.</param>
/// <returns>The lines joined with a bar; empty when the build has none.</returns>
function BuildErrors(const pLog: string): string;
begin
  var Errors: TArray<string>:= [];
  for var Line: string in pLog.Replace(#13#10, #10).Split([#10]) do
    if S8Match(Line, '\bError\b|E2\d{3}|F2\d{3}|Fatal') then
      Errors:= Errors + [Line];
  Result:= string.Join(' | ', Errors);
end;

procedure TDLPs2601aFlowEngineTest.SetupFixture;
begin
  FRec:= TS8Rec.Create(METHOD_NAME);
  var Work: string:= TDLWorkDir.New('ps2601a-flow');
  try
    var Log: string:= BuildProgram(Work);
    var Errors: string:= BuildErrors(Log);
    var Built: Boolean:= (Errors = '') and ContainsStr(Log, 'BUILD_EXITCODE=0');
    FRec.Add(ID_BUILD, Built, if Errors = '' then Log else Errors);
    if not Built then
      Exit;
    for var Dll: string in TDirectory.GetFiles(TDLPaths.Repo('third_party\dll-win64'), 'tree-sitter*.dll') do  // dl:ok repeated-string-literal@ad75 -- REVIEWED 2026-12-23 PS26-01A: a folder and a mask of independent twins; each twin names its own companions, as the areas are owned by different lanes
      TDLWorkDir.CopyInto(Dll, Work);
    var Run: TDLProcResult:= TDLProcess.Run(TPath.Combine(Work, 'FlowEngineTests.exe'), [], Work);
    var Known: TArray<string>:= TC4Registry.Ids(METHOD_NAME);
    var Unlisted: TArray<string>:= [];
    for var Line: string in Run.Both.Replace(#13#10, #10).Split([#10]) do
    begin
      if not (Line.StartsWith(PASS_MARK) or Line.StartsWith(FAIL_MARK)) then
        Continue;
      var Id: string:= Line.Substring(PASS_MARK.Length);
      if TArray.Contains<string>(Known, Id) then
        FRec.Add(Id, Line.StartsWith(PASS_MARK), Line)
      else
        Unlisted:= Unlisted + [Id];
    end;
    FRec.Add(ID_EXIT, (Run.ExitCode = 0) and (Length(Unlisted) = 0), Format('exit=%d unlisted=%s last=%s', [Run.ExitCode, string.Join(' | ', Unlisted), S8LastLine(Run.Both)]));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLPs2601aFlowEngineTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2601aFlowEngineTest.T1FlowEngineCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add(METHOD_NAME, [ID_BUILD, ID_EXIT,
    'ifElse: cfg built', 'ifElse: not skipped', 'ifElse: >= 5 blocks', 'ifElse: entry has a successor', 'while: built + not skipped',
    'while: has a back-edge', 'goto: routine marked Skipped', 'for: built + not skipped', 'for: records 1 loop var', 'for: loop var is "i"',
    'try: built + not skipped', 'try: Exit reachable from Entry', 'bare exit: built + not skipped', 'bare exit: the exit statement is in a block',
    'bare exit: exactly one successor', 'bare exit: successor is the CFG Exit block', 'bare exit: does not fall through to the code after the guard',
    'exit(v): built + not skipped', 'exit(v): the exit statement is in a block', 'exit(v): successor is the CFG Exit block',
    'exit(v): does not fall through to the code after the guard', 'break: built + not skipped', 'break: the break statement is in a block',
    'break: exactly one successor', 'break: rest of the loop body is unreachable from it', 'break: the loop header is unreachable from it',
    'continue: built + not skipped', 'continue: the continue statement is in a block', 'continue: exactly one successor',
    'continue: its successor is the loop header', 'solver: cfg built', 'solver: solved', 'solver: reaches true at Exit', 'def-assign: built',
    'def-assign: x must-assigned at Exit', 'def-assign: Result must-assigned at Exit', 'def-assign-may: x may at Exit',
    'def-assign-may: x NOT must at Exit', 'liveness: value param "a" live at entry', 'liveness: local "x" not live at entry',
    'escape: created+unfreed is open at exit', 'escape: freed is not open at exit', 'freedstate: linear raw-free -> must-dangling at exit',
    'freedstate: linear raw-free -> may-dangling at exit', 'freedstate: reassign-between -> still ends dangling (final Free)',
    'freedstate: reassign-after-free clears dangling (must)', 'freedstate: reassign-after-free clears dangling (may)',
    'freedstate: FreeAndNil -> not dangling (must)', 'freedstate: FreeAndNil -> not dangling (may)', 'freedstate: branch-merge -> may-dangling',
    'freedstate: branch-merge -> NOT must-dangling', 'boundary-liveness: cfg built + not skipped', 'boundary-liveness: var table has x and y',
    'boundary-liveness: found "x := a"', 'boundary-liveness: after "x := a", x is live', 'boundary-liveness: after "x := a", y is not live',
    'boundary-liveness: found "writeln(y)"', 'boundary-liveness: after "Writeln(y)", x is not live',
    'boundary-liveness: after "Writeln(y)", y is not live', 'boundary-liveness: before "Writeln(y)", y is live',
    'boundary-liveness: before "Writeln(y)", x is not live']);
  TDUnitX.RegisterTestFixture(TDLPs2601aFlowEngineTest);

end.
