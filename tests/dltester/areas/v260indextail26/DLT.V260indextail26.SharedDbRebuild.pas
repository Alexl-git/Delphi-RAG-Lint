unit DLT.V260indextail26.SharedDbRebuild;

/// <summary>INDEXTAIL26 (2.6). (b) Two manifest sections may name one database: `index --all --rebuild` clears it
/// once, before the first of them, and never runs two of them at the same time, so the files of both are present
/// afterwards. A section with a database of its own is still cleared. (a) An edit of only the .dof beside a .dpr
/// replaces the symbols of the old defines; beside a .dproj the .dof decides nothing, so nothing is re-parsed.</summary>
/// <remarks>Black-box: SPAWNS the engine (TDLPaths.EngineExe) for `index --all --config &lt;scratch&gt;` into a scratch
/// outDir; no real DB is touched. The files a database holds are read with `sql --json`.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>`index --all` over sections that share a database, and over a legacy project's .dof.</summary>
  [TestFixture]
  [Category('v260indextail26')]
  TDLTV260IndexTailTest = class
  public
    /// <summary>Sequential (--jobs 1) --rebuild, twice: the files of both sections are present, exit 0.</summary>
    [Test] procedure SharedDb_RebuildSequential_KeepsBothSections;
    /// <summary>Parallel (--jobs 3) --rebuild, twice: the files of both sections are present, exit 0.</summary>
    [Test] procedure SharedDb_RebuildParallel_KeepsBothSections;
    /// <summary>Parallel plain run: the two sections do not collide on the database's index lock, exit 0.</summary>
    [Test] procedure SharedDb_PlainParallel_KeepsBothSections;
    /// <summary>Control: --rebuild still empties a shared database once -- a row outside every section is gone.</summary>
    [Test] procedure SharedDb_Rebuild_StillClearsOnce;
    /// <summary>Control: a section with its own database is still cleared by --rebuild, sequential and parallel.</summary>
    [Test] procedure OwnDb_Rebuild_StillClears;
    /// <summary>A changed define in the .dof: after a plain index the old branch's symbol is gone and the new one is there.</summary>
    [Test] procedure DofEdit_ReplacesOldSymbols;
    /// <summary>Control: with a .dproj beside the .dpr, an edit of the .dof parses nothing (attempted=0).</summary>
    [Test] procedure DofEdit_WithDproj_ParsesNothing;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.WorkDir;

const
  CRLF = #13#10;
  INDEX_TIMEOUT_MS = 180000;
  JOBS_SEQUENTIAL = 1;
  JOBS_PARALLEL = 3;
  SHARED_DB = 'shared.sqlite';
  DPR_TEXT = 'program Legacy;' + CRLF + CRLF + '{$IFDEF NEWDEF}' + CRLF + 'procedure NewWork;' + CRLF + '{$ELSE}' + CRLF +
    'procedure OldWork;' + CRLF + '{$ENDIF}' + CRLF + 'begin' + CRLF + 'end;' + CRLF + CRLF + 'begin' + CRLF + 'end.' + CRLF;
  DPROJ_TEXT = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>Legacy.dpr</MainSource></PropertyGroup></Project>' + CRLF;

type
  /// <summary>One scratch root: a folder per section and one manifest.</summary>
  TFixture = record
    /// <summary>The scratch root.</summary>
    Root: string;
    /// <summary>The manifest passed as --config.</summary>
    Cfg: string;
    /// <summary>The full path of a folder or file below the root.</summary>
    /// <param name="pRelative">Path relative to the root.</param>
    /// <returns>The absolute path.</returns>
    function At(const pRelative: string): string;
  end;

function TFixture.At(const pRelative: string): string;
begin
  Result:= TPath.Combine(Root, pRelative);
end;

/// <summary>Writes one unit with one routine.</summary>
/// <param name="pFolder">Existing or new folder.</param>
/// <param name="pUnit">Unit name, also the file's base name.</param>
procedure WriteUnit(const pFolder, pUnit: string);
begin
  TDirectory.CreateDirectory(pFolder);
  TFile.WriteAllText(TPath.Combine(pFolder, pUnit + '.pas'), 'unit ' + pUnit + ';' + CRLF + 'interface' + CRLF +
    'procedure Do' + pUnit + ';' + CRLF + 'implementation' + CRLF + 'procedure Do' + pUnit + ';' + CRLF + 'begin' + CRLF +
    'end;' + CRLF + 'end.' + CRLF, TEncoding.ASCII);
end;

/// <summary>One manifest section as JSON.</summary>
/// <param name="pName">Section name.</param>
/// <param name="pDb">Database file name inside outDir.</param>
/// <param name="pFolder">The folder it includes.</param>
/// <returns>The JSON object text.</returns>
function Section(const pName, pDb, pFolder: string): string;
begin
  Result:= '{ "name": "' + pName + '", "db": "' + pDb + '", "include": ["' + pFolder.Replace('\', '\\') + '"] }';
end;

/// <summary>Writes the manifest of a fixture.</summary>
/// <param name="pFx">The fixture; its Cfg file is replaced.</param>
/// <param name="pSections">The sections, in plan order.</param>
procedure WriteManifest(const pFx: TFixture; const pSections: TArray<string>);
begin
  TFile.WriteAllText(pFx.Cfg, '{ "settings": { "defaultPlatform": "Win64" }, "indexes": { "outDir": "' +
    pFx.At('out').Replace('\', '\\') + '", "sections": [ ' + string.Join(', ', pSections) + ' ] } }', TEncoding.ASCII);
end;

/// <summary>A scratch root with an empty outDir; no manifest yet.</summary>
/// <param name="pTag">Scratch tag.</param>
/// <returns>The fixture.</returns>
function NewFixture(const pTag: string): TFixture;
begin
  Result:= Default(TFixture);
  Result.Root:= TDLWorkDir.New(pTag);
  Result.Cfg:= Result.At('cfg.json');
  TDirectory.CreateDirectory(Result.At('out'));
end;

/// <summary>Sections A and B on one database, section C (between them) on its own.</summary>
/// <param name="pTag">Scratch tag.</param>
/// <returns>The fixture; nothing is indexed yet.</returns>
function SharedFixture(const pTag: string): TFixture;
begin
  Result:= NewFixture(pTag);
  WriteUnit(Result.At('a'), 'UnitA');
  WriteUnit(Result.At('b'), 'UnitB');
  WriteUnit(Result.At('c'), 'UnitC');
  WriteManifest(Result, [Section('SecA', SHARED_DB, Result.At('a')), Section('SecC', 'own.sqlite', Result.At('c')),
    Section('SecB', SHARED_DB, Result.At('b'))]);
end;

/// <summary>Runs `index --all` and asserts exit 0.</summary>
/// <param name="pFx">The fixture.</param>
/// <param name="pJobs">The --jobs value.</param>
/// <param name="pExtra">More switches, e.g. --rebuild.</param>
/// <returns>The run's whole output.</returns>
function IndexAllOutput(const pFx: TFixture; pJobs: Integer; const pExtra: TArray<string>): string;
begin
  var Args: TArray<string>:= ['index', '--all', '--config', pFx.Cfg, '--jobs', IntToStr(pJobs)];
  Args:= Args + pExtra;
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, Args, pFx.Root, INDEX_TIMEOUT_MS);
  Result:= R.Both;
  Assert.AreEqual(0, Integer(R.ExitCode), 'index --all: ' + Result);
end;

/// <summary>Runs `index --all`, asserts exit 0 and drops the output.</summary>
/// <param name="pFx">The fixture.</param>
/// <param name="pJobs">The --jobs value.</param>
/// <param name="pExtra">More switches, e.g. --rebuild.</param>
procedure RunIndexAll(const pFx: TFixture; pJobs: Integer; const pExtra: TArray<string>);
begin
  var Ignored: string:= IndexAllOutput(pFx, pJobs, pExtra);
  Assert.AreNotEqual('', Ignored, 'index --all prints its sections');
end;

/// <summary>Asserts whether a database holds a file of that name.</summary>
/// <param name="pFx">The fixture.</param>
/// <param name="pDb">Database file name inside outDir.</param>
/// <param name="pFile">File name without a path.</param>
/// <param name="pExpected">How many rows: 1 present, 0 absent.</param>
procedure AssertFileRows(const pFx: TFixture; const pDb, pFile: string; pExpected: Integer);
begin
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['sql', '--db', pFx.At('out\' + pDb), '--json',
    '--query', 'SELECT path FROM files'], pFx.Root, INDEX_TIMEOUT_MS);
  Assert.AreEqual(0, Integer(R.ExitCode), 'sql: ' + R.Both);
  Assert.AreEqual(pExpected, Integer(TRegEx.Matches(R.StdOut, '\b' + TRegEx.Escape(pFile) + '"').Count),
    pFile + ' rows in ' + pDb + ': ' + R.Both);
end;

/// <summary>Indexes the shared fixture once and asserts every section's file is there.</summary>
/// <param name="pFx">The shared fixture.</param>
/// <param name="pJobs">The --jobs value.</param>
/// <param name="pExtra">The mode switches.</param>
procedure IndexAndCheck(const pFx: TFixture; pJobs: Integer; const pExtra: TArray<string>);
begin
  RunIndexAll(pFx, pJobs, pExtra);
  AssertFileRows(pFx, SHARED_DB, 'UnitA.pas', 1);
  AssertFileRows(pFx, SHARED_DB, 'UnitB.pas', 1);
  AssertFileRows(pFx, 'own.sqlite', 'UnitC.pas', 1);
end;

/// <summary>Indexes a shared fixture twice: into a new database, then into the filled one.</summary>
/// <param name="pTag">Scratch tag.</param>
/// <param name="pJobs">The --jobs value.</param>
/// <param name="pExtra">The mode switches.</param>
procedure CheckBothSectionsPresent(const pTag: string; pJobs: Integer; const pExtra: TArray<string>);
begin
  var Fx: TFixture:= SharedFixture(pTag);
  IndexAndCheck(Fx, pJobs, pExtra);
  IndexAndCheck(Fx, pJobs, pExtra);
end;

procedure TDLTV260IndexTailTest.SharedDb_RebuildSequential_KeepsBothSections;
begin
  CheckBothSectionsPresent('v260itseq', JOBS_SEQUENTIAL, ['--rebuild']);
end;

procedure TDLTV260IndexTailTest.SharedDb_RebuildParallel_KeepsBothSections;
begin
  CheckBothSectionsPresent('v260itpar', JOBS_PARALLEL, ['--rebuild']);
end;

procedure TDLTV260IndexTailTest.SharedDb_PlainParallel_KeepsBothSections;
begin
  CheckBothSectionsPresent('v260itplain', JOBS_PARALLEL, nil);
end;

procedure TDLTV260IndexTailTest.SharedDb_Rebuild_StillClearsOnce;
begin
  for var Jobs: Integer in TArray<Integer>.Create(JOBS_SEQUENTIAL, JOBS_PARALLEL) do
  begin
    var Fx: TFixture:= SharedFixture('v260itonce' + IntToStr(Jobs));
    WriteUnit(Fx.At('old'), 'UnitOld');
    var Final: string:= TFile.ReadAllText(Fx.Cfg);
    WriteManifest(Fx, [Section('SecOld', SHARED_DB, Fx.At('old'))]);
    RunIndexAll(Fx, JOBS_SEQUENTIAL, nil);
    AssertFileRows(Fx, SHARED_DB, 'UnitOld.pas', 1);
    TFile.WriteAllText(Fx.Cfg, Final, TEncoding.ASCII);
    RunIndexAll(Fx, Jobs, ['--rebuild']);
    AssertFileRows(Fx, SHARED_DB, 'UnitOld.pas', 0);
  end;
end;

procedure TDLTV260IndexTailTest.OwnDb_Rebuild_StillClears;
begin
  var Cleared: TRegEx:= TRegEx.Create('--rebuild: cleared 1 indexed file\(s\) from .*own\.sqlite');
  for var Jobs: Integer in TArray<Integer>.Create(JOBS_SEQUENTIAL, JOBS_PARALLEL) do
  begin
    var Fx: TFixture:= SharedFixture('v260itown' + IntToStr(Jobs));
    WriteManifest(Fx, [Section('SecA', 'other.sqlite', Fx.At('a')), Section('SecC', 'own.sqlite', Fx.At('c'))]);
    RunIndexAll(Fx, JOBS_SEQUENTIAL, nil);
    var Output: string:= IndexAllOutput(Fx, Jobs, ['--rebuild']);
    Assert.IsTrue(Cleared.IsMatch(Output), 'own.sqlite cleared: ' + Output);
    AssertFileRows(Fx, 'own.sqlite', 'UnitC.pas', 1);
  end;
end;

/// <summary>A folder section holding Legacy.dpr and a .dof that defines OTHER, indexed once.</summary>
/// <param name="pTag">Scratch tag.</param>
/// <param name="pWithDproj">True puts a Legacy.dproj beside the .dpr.</param>
/// <returns>The indexed fixture, its .dof then edited to define NEWDEF.</returns>
function EditedDofFixture(const pTag: string; pWithDproj: Boolean): TFixture;  // dl:ok boolean-flag-parameter@71d7 -- REVIEWED 2026-12-24 INDEXTAIL26: the one difference between the positive test and its control
begin
  Result:= NewFixture(pTag);
  TDirectory.CreateDirectory(Result.At('src'));
  TFile.WriteAllText(Result.At('src\Legacy.dpr'), DPR_TEXT, TEncoding.ASCII);
  if pWithDproj then TFile.WriteAllText(Result.At('src\Legacy.dproj'), DPROJ_TEXT, TEncoding.ASCII);
  TFile.WriteAllText(Result.At('src\Legacy.dof'), '[Directories]' + CRLF + 'Conditionals=OTHER' + CRLF, TEncoding.ASCII);
  WriteManifest(Result, [Section('Dof', 'dof.sqlite', Result.At('src'))]);
  RunIndexAll(Result, JOBS_SEQUENTIAL, nil);
  TFile.WriteAllText(Result.At('src\Legacy.dof'), '[Directories]' + CRLF + 'Conditionals=NEWDEF' + CRLF, TEncoding.ASCII);
end;

/// <summary>Asserts whether the dof database declares a routine.</summary>
/// <param name="pFx">The fixture.</param>
/// <param name="pName">Routine name.</param>
/// <param name="pCount">Expected number of symbols of that name.</param>
procedure AssertSymbolCount(const pFx: TFixture; const pName: string; pCount: Integer);
begin
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['sql', '--db', pFx.At('out\dof.sqlite'), '--json',
    '--query', 'SELECT name FROM symbols'], pFx.Root, INDEX_TIMEOUT_MS);
  Assert.AreEqual(pCount, Integer(TRegEx.Matches(R.StdOut, '"' + pName + '"').Count), pName + ': ' + R.Both);
end;

procedure TDLTV260IndexTailTest.DofEdit_ReplacesOldSymbols;
begin
  var Fx: TFixture:= EditedDofFixture('v260itdof', False);
  AssertSymbolCount(Fx, 'OldWork', 1);
  RunIndexAll(Fx, JOBS_SEQUENTIAL, nil);
  AssertSymbolCount(Fx, 'OldWork', 0);
  AssertSymbolCount(Fx, 'NewWork', 1);
end;

procedure TDLTV260IndexTailTest.DofEdit_WithDproj_ParsesNothing;
begin
  var Fx: TFixture:= EditedDofFixture('v260itdproj', True);
  var Output: string:= IndexAllOutput(Fx, JOBS_SEQUENTIAL, nil);
  Assert.IsTrue(TRegEx.IsMatch(Output, '\battempted=0\b'), 'nothing re-parsed: ' + Output);
  AssertSymbolCount(Fx, 'OldWork', 1);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV260IndexTailTest);

end.
