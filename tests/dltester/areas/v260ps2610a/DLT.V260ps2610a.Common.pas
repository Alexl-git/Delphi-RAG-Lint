unit DLT.V260ps2610a.Common;

/// <summary>Shared steps of the v260ps2610a twins (PS26-10A): a private copy of the top-level tests\fixtures files, the gated dcc64 build of a fixture program, the compile guard over its build log, and the small stdout checks of the old .bat fixtures.</summary>
/// <remarks>Nothing is written outside the scratch folder: the programs are compiled from the repository sources with -E / -NU / -N0 into scratch, and every database or output file is a scratch file. DL_PS2610A_ROOT points the compiled sources at a mutated mirror for the RED runs. Not thread-safe (one fixture at a time).</remarks>

interface

uses
  DLT.Process,
  DLT.T4e7.Common;

type
  /// <summary>One fixture working tree: scratch\tests\fixtures plus the engine under test.</summary>
  TPs2610aTree = class
  strict private
    FFx: TT4e7Fx;
    FProblem: string;
  public
    /// <summary>Copies the top-level files of tests\fixtures and its T13_config folder into a fresh scratch tree.</summary>
    /// <param name="pTag">Scratch folder tag.</param>
    constructor Create(const pTag: string);
    /// <summary>Deletes the scratch tree.</summary>
    destructor Destroy; override;
    /// <summary>The scratch root (stands for the repository root the .bat fixtures ran in).</summary>
    /// <returns>Absolute folder.</returns>
    function Work: string;
    /// <summary>A file of the scratch tests\fixtures folder.</summary>
    /// <param name="pName">File name.</param>
    /// <returns>Absolute path.</returns>
    function Fix(const pName: string): string;
    /// <summary>Forgets the problem of the previous fixture.</summary>
    procedure Start;
    /// <summary>The first problem since Start, '' when none.</summary>
    /// <returns>Text in the wording of the old FAIL line.</returns>
    function Problem: string;
    /// <summary>Records a problem when a condition is false; only the first one is kept.</summary>
    /// <param name="pOk">The condition.</param>
    /// <param name="pProblem">Problem text.</param>
    procedure Need(pOk: Boolean; const pProblem: string);
    /// <summary>Needs a text to hold a needle (findstr /c:, case-sensitive).</summary>
    /// <param name="pText">Captured output.</param>
    /// <param name="pNeedle">Wanted text.</param>
    /// <param name="pProblem">Problem text when it is absent.</param>
    procedure NeedText(const pText, pNeedle, pProblem: string);
    /// <summary>Runs the engine under test in the scratch root.</summary>
    /// <param name="pArgs">Arguments.</param>
    /// <returns>The run result; a timeout is recorded as a problem.</returns>
    function Engine(const pArgs: array of string): TDLProcResult;
    /// <summary>Runs the engine under test in a folder below the scratch root.</summary>
    /// <param name="pSubDir">Current folder, relative to the scratch root.</param>
    /// <param name="pArgs">Arguments.</param>
    /// <returns>The run result; a timeout is recorded as a problem.</returns>
    function EngineIn(const pSubDir: string; const pArgs: array of string): TDLProcResult;
    /// <summary>Runs the engine with a file as stdin (serve / lsp).</summary>
    /// <param name="pArgs">Arguments.</param>
    /// <param name="pStdIn">Input file.</param>
    /// <returns>Its stdout; a timeout is recorded as a problem.</returns>
    function EngineFed(const pArgs: array of string; const pStdIn: string): string;
    /// <summary>Compiles tests\fixtures\pName.dpr into scratch tests\fixtures with the gated dcc64.</summary>
    /// <param name="pName">Program name without extension.</param>
    /// <param name="pSwitches">Extra dcc64 switches; -U folders are relative to src.</param>
    /// <returns>The compiler output.</returns>
    /// <remarks>Does not delete an exe that is already there: the compile guard must catch a stale one.</remarks>
    function Compile(const pName, pSwitches: string): string;
    /// <summary>Runs a built fixture program in the scratch root.</summary>
    /// <param name="pName">Program name without extension.</param>
    /// <returns>The run result; a timeout is recorded as a problem.</returns>
    function RunProgram(const pName: string): TDLProcResult;
  end;

  /// <summary>Static helpers of the v260ps2610a twins.</summary>
  TPs2610a = class
  public
    /// <summary>The compile guard: why a dcc64 log does not describe a successful compile.</summary>
    /// <param name="pLog">Compiler output.</param>
    /// <returns>'' for a good log, else 'compile failed: ...' (an Error: / Fatal: line, or no "N lines," summary).</returns>
    /// <remarks>Judges the log only, so a stale exe of an earlier build cannot hide a failed compile.</remarks>
    class function CompileFault(const pLog: string): string;
    /// <summary>Whether a text has a line that is exactly the wanted one (findstr /x, case-sensitive).</summary>
    /// <param name="pText">Captured output.</param>
    /// <param name="pLine">Wanted line.</param>
    /// <returns>True when the line is there.</returns>
    class function HasLine(const pText, pLine: string): Boolean;
    /// <summary>The source root of the compiled fixtures: DL_PS2610A_ROOT when set, else the repository root.</summary>
    /// <param name="pRelative">Path below the root.</param>
    /// <returns>Absolute path.</returns>
    class function Root(const pRelative: string): string;
  end;

const
  /// <summary>Every engine source folder, relative to src, in search order (T2..T7 and T57 link most of the engine).</summary>
  PS2610A_ENGINE_DIRS = 'preprocess;core;config;context;diagnostics;doc;forms;index;lint;lint\v151;lint\v220;ai;charts;cli;pipemod;site;lint\fixers;lint\v152;lint\v154;lint\v156;' +
    'lint\v163;lint\v164;lint\v165;lint\v166;lint\v167;lint\v168;lint\v169;lint\v171;lint\v200;lint\v210;lsp;mcp;output;parser;project;query;refactor;report;resolver;sql;storage;workspace;analysis';

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common;

const
  FIXTURES_DIR = 'tests\fixtures';
  CONFIG_DIR = FIXTURES_DIR + '\T13_config';
  RUN_TIMEOUT_MS = 300_000;
  TAIL_LINES = 6;

class function TPs2610a.CompileFault(const pLog: string): string;
begin
  var M: TMatch:= TRegEx.Match(pLog, '(?m)^[^\r\n]*\b(Error|Fatal):[^\r\n]*');
  if M.Success then
    Exit('compile failed: ' + M.Value.Trim);
  Result:= (if TRegEx.IsMatch(pLog, '(?m)^\d+ lines, ') then '' else 'compile failed: build log has no dcc64 "N lines" summary -- no project was compiled');
end;

class function TPs2610a.HasLine(const pText, pLine: string): Boolean;
begin
  Result:= False;
  for var L: string in TT4e7.Lines(pText) do
    Result:= Result or (CompareStr(L, pLine) = 0);
end;

class function TPs2610a.Root(const pRelative: string): string;
begin
  var Over: string:= GetEnvironmentVariable('DL_PS2610A_ROOT');
  Result:= (if Over = '' then TDLPaths.Repo(pRelative) else TPath.Combine(Over, pRelative));
end;

{ Copies the files (not the subfolders) of one repository folder into the scratch tree. }
procedure CopyFiles(const pRelative, pWork: string);
begin
  var Dst: string:= TPath.Combine(pWork, pRelative);
  TDirectory.CreateDirectory(Dst);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(pRelative)) do
    TFile.Copy(F, TPath.Combine(Dst, TPath.GetFileName(F)), True);
end;

constructor TPs2610aTree.Create(const pTag: string);
begin
  inherited Create;
  FFx:= TT4e7Fx.Create(pTag);
  CopyFiles(FIXTURES_DIR, Work);
  CopyFiles(CONFIG_DIR, Work);
end;

destructor TPs2610aTree.Destroy;
begin
  FFx.Free;
  inherited Destroy;
end;

function TPs2610aTree.Work: string;
begin
  Result:= FFx.P('tree');
end;

function TPs2610aTree.Fix(const pName: string): string;
begin
  Result:= TPath.Combine(TPath.Combine(Work, FIXTURES_DIR), pName);
end;

procedure TPs2610aTree.Start;
begin
  FProblem:= '';
end;

function TPs2610aTree.Problem: string;
begin
  Result:= FProblem;
end;

procedure TPs2610aTree.Need(pOk: Boolean; const pProblem: string);  // dl:ok boolean-flag-parameter@2f20 -- REVIEWED 2026-12-23 PS26-10A: pOk is the asserted condition, not a mode switch
begin
  if (not pOk) and (FProblem = '') then
    FProblem:= pProblem;
end;

procedure TPs2610aTree.NeedText(const pText, pNeedle, pProblem: string);
begin
  Need(pText.Contains(pNeedle), pProblem + ' -- got: ' + TT4e7.Tail(pText, TAIL_LINES));
end;

function TPs2610aTree.Engine(const pArgs: array of string): TDLProcResult;
begin
  Result:= EngineIn('', pArgs);
end;

function TPs2610aTree.EngineIn(const pSubDir: string; const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TT3.Exe, pArgs, TPath.Combine(Work, pSubDir), RUN_TIMEOUT_MS);
  Need(not Result.TimedOut, 'TIMEOUT: engine ' + string.Join(' ', pArgs));
end;

function TPs2610aTree.EngineFed(const pArgs: array of string; const pStdIn: string): string;
begin
  var R: TDLProcResult:= TDLProcess.RunStdIn(TT3.Exe, pArgs, pStdIn, Work, RUN_TIMEOUT_MS);
  Need(not R.TimedOut, 'TIMEOUT: engine ' + string.Join(' ', pArgs));
  Result:= R.StdOut;
end;

function TPs2610aTree.Compile(const pName, pSwitches: string): string;
begin
  var Dcu: string:= FFx.P('dcu\' + pName);
  TDirectory.CreateDirectory(Dcu);
  var Dpr: string:= TPs2610a.Root(FIXTURES_DIR + '\' + pName + '.dpr');
  var Line: string:= Format('dcc64 -Q -B %s -E"%s" -NU"%s" -N0"%s" "%s"', [pSwitches, TPath.GetDirectoryName(Fix(pName)), Dcu, Dcu, Dpr]);
  Result:= TT4e7.GatedBat(FFx.P('bat'), pName + '.bat', ['cd /d "' + TPs2610a.Root('src') + '"', Line]).Both;
end;

{ A captured output file as text; the ANSI code page takes any byte, so a program that prints a non-ASCII path stays readable. }
function Captured(const pFile: string): string;
begin
  Result:= TEncoding.ANSI.GetString(TFile.ReadAllBytes(pFile));
end;

function TPs2610aTree.RunProgram(const pName: string): TDLProcResult;
begin
  var Bat: string:= FFx.P(pName + '_run.bat');
  TFile.WriteAllText(Bat, Format('@"%s" > "%s.out" 2> "%s.err"'#13#10, [Fix(pName + '.exe'), Bat, Bat]), TEncoding.ASCII);
  Result:= TDLProcess.Run('cmd.exe', ['/c', Bat], Work, RUN_TIMEOUT_MS);
  Result.StdOut:= Captured(Bat + '.out');
  Result.StdErr:= Captured(Bat + '.err');
  Need(not Result.TimedOut, 'TIMEOUT: ' + pName);
end;

end.
