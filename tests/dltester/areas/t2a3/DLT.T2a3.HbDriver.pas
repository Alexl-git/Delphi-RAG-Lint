unit DLT.T2a3.HbDriver;

/// <summary>Happens-before driver kit of the t2a3 check-init twins. TDLHbDriver builds and runs a test driver (RecvDriver / SolveDriver, tests\fixtures\happens-before\*-driver)
/// for the t2a3 check-init twins: the compiled program calls the query unit directly and prints the same JSON the verb
/// `check-init --json` prints, so a twin can compare the in-process answer with the CLI answer.</summary>
/// <remarks>Twin kit of tests\autotest\run_check_init_receiver.ps1 and run_check_init_verdicts.ps1 (driver mode): the same
/// dcc64 command line, the same four companion files copied from the engine folder. Single-threaded; the caller owns the
/// scratch folder and drops it.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>Raised when an answer is asked of a driver that did not build.</summary>
  EDLHbDriver = class(Exception);

  /// <summary>One compiled driver.</summary>
  TDLHbDriver = class
  strict private
    FExe: string;
    FNote: string;
  public
    /// <summary>Compiles the driver into pWork and copies the engine's companion files beside it.</summary>
    /// <param name="pWork">Scratch folder (created when missing).</param>
    /// <param name="pFolder">Folder of the driver under tests\fixtures\happens-before (e.g. 'recv-driver').</param>
    /// <param name="pName">Driver program name without extension (e.g. 'RecvDriver').</param>
    /// <remarks>A failed build does not raise: Exe stays empty and Note holds the first compiler errors.</remarks>
    constructor Create(const pWork, pFolder, pName: string);
    /// <summary>Runs the driver on one target.</summary>
    /// <param name="pDb">Database the fixture was indexed into.</param>
    /// <param name="pTarget">QName of the field or variable.</param>
    /// <param name="pMaxRoutines">--max-routines value; 0 = not passed.</param>
    /// <param name="pWork">Working folder of the child.</param>
    /// <param name="pCode">The driver's exit code.</param>
    /// <returns>Its stdout, trimmed, with LF line ends (what PowerShell's `-join` of the output lines gave).</returns>
    /// <exception cref="EDLHbDriver">The driver was not built.</exception>
    function Answer(const pDb, pTarget: string; pMaxRoutines: Integer; const pWork: string; out pCode: Integer): string;
    /// <summary>Zeroes every "ms":N field, as the runners' $norm does, so a CLI answer can equal a --stable driver answer.</summary>
    /// <param name="pText">An answer text.</param>
    /// <returns>The text with "ms":0.</returns>
    class function NormMs(const pText: string): string;
    /// <summary>Converts CRLF to LF.</summary>
    /// <param name="pText">A text.</param>
    /// <returns>The text with LF line ends.</returns>
    class function Unix(const pText: string): string;
    /// <summary>Full path of the built driver; '' when the build failed.</summary>
    property Exe: string read FExe;
    /// <summary>The first compiler errors of a failed build; '' after a good one.</summary>
    property Note: string read FNote;
  end;

  /// <summary>In-process port of tests\fixtures\happens-before\solve-driver\SolveDriver.dpr: the same call the compiled driver
  /// makes (CheckInit, HbAnswerJson, HbExitCode) with budget.ms zeroed (--stable).</summary>
  /// <remarks>Not thread-safe (clears the shared parse cache after each call).</remarks>
  TDLHbInProc = class
  public
    /// <summary>Asks the solver exactly as SolveDriver --db D --target T [--max-routines N] --stable does.</summary>
    /// <param name="pDb">Project database of the staged fixture.</param>
    /// <param name="pTarget">Target QName.</param>
    /// <param name="pMax">--max-routines value, 0 = not passed.</param>
    /// <param name="pCode">Out: HbExitCode of the answer (0 SET, 1 otherwise).</param>
    /// <returns>The answer JSON, trimmed.</returns>
    /// <remarks>An unknown or ambiguous target raises EHbUsage out of CheckInit, as the compiled driver's exit 2.</remarks>
    class function Answer(const pDb, pTarget: string; pMax: Integer; out pCode: Integer): string;
  end;
implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Query.HappensBefore,
  DRagLint.Query.HappensBefore.Render,
  DRagLint.Query.HappensBefore.Types,
  DLT.Paths,
  DLT.Process;

const
  RSVARS = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@5c05 -- REVIEWED 2026-12-18 TESTCONVY: the installed Delphi rsvars.bat, as in the retired runners (their dcc64 batch); a missing file fails the driver build, which the twin reports as the build note
  BUILD_TIMEOUT_MS = 600000;
  NOTE_MAX = 600;
  SRC_DIRS: array[0..43] of string = (
    'ai', 'analysis', 'charts', 'cli', 'config', 'context', 'core', 'diagnostics', 'doc', 'forms', 'index',
    'lint', 'lsp', 'mcp', 'output', 'parser', 'pipemod', 'preprocess', 'project', 'query', 'refactor',
    'report', 'resolver', 'site', 'sql', 'storage', 'workspace', 'lint\fixers', 'lint\v151', 'lint\v152',
    'lint\v154', 'lint\v156', 'lint\v163', 'lint\v164', 'lint\v165', 'lint\v166', 'lint\v167', 'lint\v168',
    'lint\v169', 'lint\v171', 'lint\v200', 'lint\v210', 'lint\v220', 'lint\v280');
  COMPANIONS: array[0..3] of string = ('sqlite3.dll', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll');

constructor TDLHbDriver.Create(const pWork, pFolder, pName: string);
begin
  inherited Create;
  TDirectory.CreateDirectory(pWork);
  var Dcu: string:= TPath.Combine(pWork, 'dcu');
  TDirectory.CreateDirectory(Dcu);
  var Paths: string:= '';
  for var D: string in SRC_DIRS do
    Paths:= Paths + TDLPaths.Repo('src\' + D) + ';';
  Paths:= Paths + TDLPaths.Repo('third_party\delphi-tree-sitter');
  var Dpr: string:= TDLPaths.Repo('tests\fixtures\happens-before\' + pFolder + '\' + pName + '.dpr');
  var Bat: string:= TPath.Combine(pWork, 'b.bat');
  TFile.WriteAllText(Bat, '@echo off' + #13#10 + 'call "' + RSVARS + '"' + #13#10 + 'cd /D "' + pWork + '"' + #13#10 +
    'dcc64 -B -Q -NU"' + Dcu + '" -E"' + pWork + '" -U"' + Paths + '" -I"' + Paths + '" ' +
    '-NSSystem;Xml;Data;Datasnap;Web;Soap;Winapi;System.Win;Data.Win;Datasnap.Win;Web.Win;Soap.Win;Xml.Win "' + Dpr + '"' +
    #13#10 + 'echo BUILD_EXITCODE=%errorlevel%' + #13#10, TEncoding.ASCII);
  var R: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Bat], pWork, BUILD_TIMEOUT_MS);
  var Log: string:= R.Both;
  if (not Log.Contains('BUILD_EXITCODE=0')) or TRegEx.IsMatch(Log, 'Error: |Fatal: ') then
  begin
    for var L: string in Log.Split([#10]) do
      if TRegEx.IsMatch(L, 'Error: |Fatal: ') and (Length(FNote) < NOTE_MAX) then
        FNote:= FNote + L.Trim + ' | ';
    if FNote = '' then
      FNote:= 'no BUILD_EXITCODE=0 in the build output';
    Exit;
  end;
  var EngDir: string:= TDLPaths.ExeDir;
  var Eng: string:= TDLPaths.EngineExe;
  if Eng <> '' then
    EngDir:= ExtractFileDir(Eng);
  for var C: string in COMPANIONS do
    if TFile.Exists(TPath.Combine(EngDir, C)) then
      TFile.Copy(TPath.Combine(EngDir, C), TPath.Combine(pWork, C), True);
  var Exe: string:= TPath.Combine(pWork, pName + '.exe');
  if TFile.Exists(Exe) then
    FExe:= Exe
  else
    FNote:= 'driver not found: ' + Exe;
end;

function TDLHbDriver.Answer(const pDb, pTarget: string; pMaxRoutines: Integer; const pWork: string;
  out pCode: Integer): string;
begin
  if FExe = '' then
    raise EDLHbDriver.Create('the driver was not built: ' + FNote);
  var Args: TArray<string>:= ['--db', pDb, '--target', pTarget];
  if pMaxRoutines > 0 then
    Args:= Args + ['--max-routines', pMaxRoutines.ToString];
  Args:= Args + ['--stable'];
  var R: TDLProcResult:= TDLProcess.Run(FExe, Args, pWork);
  pCode:= R.ExitCode;
  Result:= Unix(R.StdOut).Trim;
end;

class function TDLHbDriver.NormMs(const pText: string): string;
begin
  Result:= TRegEx.Replace(Unix(pText), '"ms":\d+', '"ms":0');
end;

class function TDLHbDriver.Unix(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10);
end;

class function TDLHbInProc.Answer(const pDb, pTarget: string; pMax: Integer; out pCode: Integer): string;
begin
  var Opts: THbOptions:= Default(THbOptions);
  if pMax > 0 then
    Opts.MaxRoutines:= pMax;
  try
    var A:= CheckInit(pDb, pTarget, '', Opts);
    A.Budget.Ms:= 0;
    Result:= HbAnswerJson(A).Trim;
    pCode:= HbExitCode(A);
  finally
    TAstParseCache.Clear;
  end;
end;

end.