unit DragLint.Plugin.DiagnoseText;

{ What the Diagnose rows say about an index and about the graph viewer. No ToolsAPI, so a test can ask for every state. }

interface

type
  /// <summary>How a row reads: healthy, suspicious or broken.</summary>
  TDiagLevel = (dlOk, dlWarn, dlBad);

  /// <summary>One row: caption, text and level.</summary>
  TDiagRow = record
    Caption: string;
    Value  : string;
    Level  : TDiagLevel;
  end;

  /// <summary>What `drag-lint info --json` says about one index.</summary>
  TIndexState = record
    /// <summary>current, reparse-owed, incomplete ...; '' = the engine gave no answer.</summary>
    Verdict: string;
    /// <summary>The last index run did not finish. The verdict can be another one: reparse-owed ranks higher.</summary>
    Incomplete: Boolean;
    /// <summary>Which run it was and how far it came.</summary>
    Reason: string;
    /// <summary>The engine's own repair text; for the verdict incomplete it is the interrupted command.</summary>
    Remedy: string;
    /// <summary>Files in the index; 0 = not known (an engine before 2.8 does not say it).</summary>
    Files: Integer;
  end;

  /// <summary>Which index it is; needed for the command that repairs it.</summary>
  TIndexPlace = record
    Db: string;
    /// <summary>The project file; '' = not known.</summary>
    Project: string;
    /// <summary>The menu item of the plugin rebuilds exactly this index.</summary>
    InMenu: Boolean;
    /// <summary>The index of RTL, VCL and third-party sources, not of a project.</summary>
    IsLibrary: Boolean;
    /// <summary>win32 or win64; for a library only.</summary>
    Platform: string;
  end;

/// <summary>The arguments of the engine that read the library index of a platform again.</summary>
/// <param name="pPlatform">The platform of RAD Studio, for example Win64.</param>
/// <returns>The arguments; '' when there is no library index for the platform (only win32 and win64 have one).</returns>
function LibraryRebuildArgs(const pPlatform: string): string;

/// <summary>What the menu item asks before it reads a library index again.</summary>
/// <param name="pPlatform">The platform of RAD Studio.</param>
/// <returns>The question; it names the expected time.</returns>
function LibraryRebuildQuestion(const pPlatform: string): string;

/// <summary>The rows about the state of an index: the state, and when something is owed the menu item and the command line.</summary>
/// <param name="pState">What the engine said.</param>
/// <param name="pPlace">Which index it is.</param>
/// <returns>One row for a healthy index, else the state first and then the steps.</returns>
function IndexStateRows(const pState: TIndexState; const pPlace: TIndexPlace): TArray<TDiagRow>;

/// <summary>The graph viewer that belongs to the engine in use, else the one beside the plugin.</summary>
/// <param name="pEngineExe">The engine the plugin runs; '' or a bare name has no folder.</param>
/// <param name="pPluginFolder">The folder of the BPL.</param>
/// <returns>The full path; '' = there is none.</returns>
function StartedGraphViewer(const pEngineExe, pPluginFolder: string): string;

/// <summary>The first graph viewer found.</summary>
/// <param name="pFolders">The folders in search order; '' is skipped.</param>
/// <returns>The full path; '' = there is none.</returns>
function FindGraphViewer(const pFolders: TArray<string>): string;

/// <summary>The row about the graph viewer.</summary>
/// <param name="pStarted">The viewer that the plugin starts; '' = none.</param>
/// <returns>Path and date of the started one; a warning when there is none.</returns>
function GraphViewerRow(const pStarted: string): TDiagRow;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DRagLint.Core.ReparseEstimate;

const
  MENU_LIBRARY     = 'drag-lint > Index & Maintenance > Rebuild Library Index';
  LIBRARY_ARGS     = 'index --all --only Library --platform %s%s';
  MENU_REBUILD     = 'drag-lint > Index & Maintenance > Rebuild Index for This Project';
  STATE_CAPTION    = '  freshness';

function Row(const pCaption, pValue: string; pLevel: TDiagLevel): TDiagRow;
begin
  Result.Caption:= pCaption;
  Result.Value  := pValue;
  Result.Level  := pLevel;
end;

function LibraryRebuildArgs(const pPlatform: string): string;
begin
  var Platform: string:= pPlatform.ToLower;
  if (Platform <> 'win32') and (Platform <> 'win64') then Exit('');
  Result:= Format(LIBRARY_ARGS, [Platform, '']);
end;

function LibraryRebuildQuestion(const pPlatform: string): string;
begin
  Result:= Format('Read the %s library index (RTL, VCL, third-party sources) again?'#13#10#13#10 +
    'Only what is out of date is read: every file when an older engine made the index, else the changed files.'#13#10 +
    'Expected time: %s. Other drag-lint jobs wait. Cancel in the drag-lint status strip stops it; this command then goes on.',
    [pPlatform, ReparseEstimate(0, {pIsLibrary=}True)]);
end;

function RepairCommand(const pPlace: TIndexPlace; const pLibraryFlag, pProjectFlag: string): string;
begin
  if pPlace.IsLibrary then
    Exit('drag-lint ' + Format(LIBRARY_ARGS, [pPlace.Platform, pLibraryFlag]));
  var Project: string:= if pPlace.Project = '' then '<file.dproj>' else '"' + pPlace.Project + '"';
  Result:= Format('drag-lint index --project %s --db "%s"%s', [Project, pPlace.Db, pProjectFlag]);
end;

{ The state, then the two ways to repair it. }
function WithSteps(const pState: TDiagRow; const pPlace: TIndexPlace; const pCommand: string): TArray<TDiagRow>;
begin
  var Menu: string:= MENU_REBUILD;
  if pPlace.IsLibrary then
    Menu:= if pPlace.InMenu then MENU_LIBRARY else 'make a ' + pPlace.Platform + ' project the active one, then ' + MENU_LIBRARY
  else if not pPlace.InMenu then Menu:= 'make its project the active one, then ' + MENU_REBUILD;
  Result:= [pState, Row('  menu', Menu, pState.Level), Row('  command line', pCommand, pState.Level)];
end;

function IndexStateRows(const pState: TIndexState; const pPlace: TIndexPlace): TArray<TDiagRow>;  // dl:ok too-many-exit-points@ccfd -- REVIEWED 2026-12-25 IDEDPI28: one exit for each verdict of the engine
const
  RESOLVE_ONLY = ' --resolve-only';
begin
  var Verdict: string:= pState.Verdict.ToLower;
  var Short: string:= 'the last index run did not finish; answers are SHORT' + (if pState.Reason = '' then '' else ' (' + pState.Reason + ')');
  if Verdict = '' then
    Exit(TArray<TDiagRow>.Create(Row(STATE_CAPTION, 'UNKNOWN -- the engine did not answer', dlWarn)));
  if Verdict = 'current' then
    Exit(TArray<TDiagRow>.Create(Row(STATE_CAPTION, 'current', dlOk)));
  if Verdict = 'reparse-owed' then
  begin
    var Text: string:= 'reparse-owed -- made by an older engine; answers are STALE; every file must be read again (' +
      ReparseEstimate(pState.Files, pPlace.IsLibrary) + ')';
    if pState.Incomplete then Text:= 'INCOMPLETE and ' + Text + '; ' + Short;
    Exit(WithSteps(Row(STATE_CAPTION, Text, dlBad), pPlace, RepairCommand(pPlace, '', '')));
  end;
  if (Verdict = 'incomplete') or pState.Incomplete then
  begin
    var Command: string:= RepairCommand(pPlace, '', '');
    if (Verdict = 'incomplete') and (pState.Remedy <> '') then
      Command:= if pState.Remedy.StartsWith('index ') then 'drag-lint ' + pState.Remedy else pState.Remedy;
    Exit(WithSteps(Row(STATE_CAPTION, 'INCOMPLETE -- ' + Short, dlBad), pPlace, Command));
  end;
  if (Verdict = 'resolve-owed') or (Verdict = 'library-resolve-owed') then
    Exit(WithSteps(Row(STATE_CAPTION, Verdict + ' -- the calls must be linked again, no file is read (seconds to minutes)', dlWarn), pPlace, RepairCommand(pPlace, RESOLVE_ONLY, RESOLVE_ONLY)));
  if Verdict = 'files-changed' then
    Exit(WithSteps(Row(STATE_CAPTION, 'files-changed -- some files changed after the last index run; only those are read again', dlWarn), pPlace, RepairCommand(pPlace, '', '')));
  { A newer engine made this index: reads are fine, but this engine refuses to write it, so a command would fail. }
  if Verdict = 'index-newer' then
    Exit(TArray<TDiagRow>.Create(Row(STATE_CAPTION, 'index-newer -- built by a NEWER engine; reads are fine, re-indexing with this one is refused -- deploy the newer engine', dlWarn)));
  Result:= [Row(STATE_CAPTION, pState.Verdict, dlWarn)];
end;

function StartedGraphViewer(const pEngineExe, pPluginFolder: string): string;
begin
  Result:= FindGraphViewer([ExtractFilePath(pEngineExe), pPluginFolder]);
end;

function FindGraphViewer(const pFolders: TArray<string>): string;
const
  NAMES: array[0..1] of string = ('drag_lint_graph.exe', 'DragLintGraphViewer.exe');
begin
  Result:= '';
  for var Folder: string in pFolders do
    if Folder <> '' then
      for var Name: string in NAMES do
        if FileExists(TPath.Combine(Folder, Name)) then Exit(TPath.Combine(Folder, Name));
end;

function GraphViewerRow(const pStarted: string): TDiagRow;
const
  CAPTION = 'Graph viewer';
  STAMP   = 'yyyy-mm-dd hh:nn';
var
  Built: TDateTime;
begin
  if pStarted = '' then
    Exit(Row(CAPTION, 'not found beside the engine or the plugin (the Graph window will not open)', dlWarn));
  if not FileAge(pStarted, Built) then Exit(Row(CAPTION, pStarted, dlOk));
  Result:= Row(CAPTION, pStarted + '   built ' + FormatDateTime(STAMP, Built), dlOk);
end;

end.
