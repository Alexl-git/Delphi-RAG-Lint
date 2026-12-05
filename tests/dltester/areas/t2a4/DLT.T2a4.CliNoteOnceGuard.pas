unit DLT.T2a4.CliNoteOnceGuard;

/// <summary>`NOTE: no index owns <project>` is printed ONCE per run: for `lint-all --project` (positive control: it IS
/// printed) and for a FOLDER lint with --project over three units (pre-fix: one per file).</summary>
/// <remarks>Twin of tests\autotest\run_cli_note_once_guard.ps1 (3 checks -> 3 tests, same expectations). Each command runs in a SPAWNED engine process (route P): the once-per-run flag lives for the whole process, so a second in-process Run prints 0 notes (found by this twin). Category t2a4.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_cli_note_once_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a4')]
  TDLT2a4CliNoteOnceGuardTest = class
  strict private
    FWork: string;
    FNotesLintAll: Integer;
    FNotesFolder: Integer;
    function Spawn(const pArgs: array of string): string;
  public
    /// <summary>Writes the unregistered project and runs both commands once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>POSITIVE CONTROL: the note is printed.</summary>
    [Test] procedure NotePrinted;
    /// <summary>lint-all --project prints the note exactly once.</summary>
    [Test] procedure NotePrintedOnceLintAll;
    /// <summary>folder lint --project prints the note exactly once (RED pre-fix: one per file).</summary>
    [Test] procedure NotePrintedOnceFolderLint;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2a4.Common;

// A fresh engine PROCESS per call: the note is once per RUN, and the in-process engine keeps its once-flag across Runs.
function TDLT2a4CliNoteOnceGuardTest.Spawn(const pArgs: array of string): string;
const
  TIMEOUT_MS = 120000;
begin
  var Exe: string:= TDLPaths.EngineExe;
  if Exe = '' then
    raise EInvalidOpException.Create('engine exe not found (set DLTESTER_ENGINE_EXE)');
  var R: TDLProcResult:= TDLProcess.Run(Exe, pArgs, FWork, TIMEOUT_MS);
  Result:= R.StdOut + R.StdErr;
end;

procedure TDLT2a4CliNoteOnceGuardTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('noteonce');
  var Proj: string:= TPath.Combine(FWork, 'proj');
  TT2a.Put(TPath.Combine(Proj, 'App.dproj'),
    ['<Project><PropertyGroup><MainSource>App.dpr</MainSource></PropertyGroup></Project>']);
  TT2a.Put(TPath.Combine(Proj, 'App.dpr'), ['program App;', 'begin', 'end.']);
  var Dproj: string:= TPath.Combine(Proj, 'App.dproj');
  FNotesLintAll:= TT2a.LinesMatching(Spawn(['lint-all', '--project', Dproj]), 'no index owns');
  for var U: string in ['uA', 'uB', 'uC'] do
    TT2a.Put(TPath.Combine(Proj, U + '.pas'), ['unit ' + U + ';', 'interface', 'implementation', 'end.']);
  FNotesFolder:= TT2a.LinesMatching(Spawn(['lint', Proj, '--project', Dproj]), 'no index owns');
end;

procedure TDLT2a4CliNoteOnceGuardTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a4CliNoteOnceGuardTest.NotePrinted;
begin
  Assert.IsTrue(FNotesLintAll >= 1, 'count=' + FNotesLintAll.ToString);
end;

procedure TDLT2a4CliNoteOnceGuardTest.NotePrintedOnceLintAll;
begin
  Assert.AreEqual(1, FNotesLintAll, 'count');
end;

procedure TDLT2a4CliNoteOnceGuardTest.NotePrintedOnceFolderLint;
begin
  Assert.AreEqual(1, FNotesFolder, 'count');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4CliNoteOnceGuardTest);

end.
