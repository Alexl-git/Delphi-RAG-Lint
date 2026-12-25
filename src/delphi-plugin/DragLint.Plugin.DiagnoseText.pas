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

/// <summary>How long it takes to read every file of an index again.</summary>
/// <param name="pFiles">Files in the index; 0 = not known.</param>
/// <param name="pIsLibrary">True for a platform library.</param>
/// <returns>For example `7 files, a few seconds`.</returns>
/// <remarks>An estimate: about four files a second, measured with projects of 7 to 200 files.</remarks>
function ReparseEstimate(pFiles: Integer; pIsLibrary: Boolean): string;  // dl:ok unused-public-symbol@cf3e -- REVIEWED 2026-12-25 IDEDPI28: the tests of the plugin ask it

/// <summary>The rows about the state of an index: the state, and when something is owed the menu item and the command line.</summary>
/// <param name="pState">What the engine said.</param>
/// <param name="pPlace">Which index it is.</param>
/// <returns>One row for a healthy index, else the state first and then the steps.</returns>
function IndexStateRows(const pState: TIndexState; const pPlace: TIndexPlace): TArray<TDiagRow>;

/// <summary>The graph viewer that the plugin starts: the first one found.</summary>
/// <param name="pFolders">The folders in search order; '' is skipped.</param>
/// <returns>The full path; '' = there is none.</returns>
function FindGraphViewer(const pFolders: TArray<string>): string;

/// <summary>The row about the graph viewer.</summary>
/// <param name="pStarted">The viewer that the plugin starts; '' = none.</param>
/// <param name="pEngines">The viewer in the folder of the engine; '' = none.</param>
/// <returns>Path and date of the started one; a warning only when it is older than the engine's, or when there is none.</returns>
function GraphViewerRow(const pStarted, pEngines: string): TDiagRow;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  { how many files are read again in a second; below QUICK_FILES the answer is "a few seconds" }
  FILES_PER_SECOND = 4;
  QUICK_FILES      = 40;
  SECONDS_A_MINUTE = 60;
  MENU_REBUILD     = 'drag-lint > Index & Maintenance > Rebuild Index for This Project';
  STATE_CAPTION    = '  freshness';

function Row(const pCaption, pValue: string; pLevel: TDiagLevel): TDiagRow;
begin
  Result.Caption:= pCaption;
  Result.Value  := pValue;
  Result.Level  := pLevel;
end;

function ReparseEstimate(pFiles: Integer; pIsLibrary: Boolean): string;
begin
  if pIsLibrary then Exit('up to an hour');
  if pFiles <= 0 then Exit('seconds for a small project, minutes for a large one');
  var Minutes: Integer:= (pFiles + FILES_PER_SECOND * SECONDS_A_MINUTE - 1) div (FILES_PER_SECOND * SECONDS_A_MINUTE);
  Result:= Format('%d file%s, ', [pFiles, if pFiles = 1 then '' else 's']) +
    (if pFiles <= QUICK_FILES then 'a few seconds' else if Minutes = 1 then 'about a minute' else Format('about %d minutes', [Minutes]));
end;

function RepairCommand(const pPlace: TIndexPlace; const pLibraryFlag, pProjectFlag: string): string;
begin
  if pPlace.IsLibrary then
    Exit(Format('drag-lint index --all --only Library --platform %s%s', [pPlace.Platform, pLibraryFlag]));
  var Project: string:= if pPlace.Project = '' then '<file.dproj>' else '"' + pPlace.Project + '"';
  Result:= Format('drag-lint index --project %s --db "%s"%s', [Project, pPlace.Db, pProjectFlag]);
end;

{ The state, then the two ways to repair it. }
function WithSteps(const pState: TDiagRow; const pPlace: TIndexPlace; const pCommand: string): TArray<TDiagRow>;
begin
  var Menu: string:= MENU_REBUILD;
  if pPlace.IsLibrary then Menu:= 'none for a library; use the command line'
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
    Exit(WithSteps(Row(STATE_CAPTION, Text, dlBad), pPlace, RepairCommand(pPlace, ' --force-reparse', '')));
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

function GraphViewerRow(const pStarted, pEngines: string): TDiagRow;
const
  CAPTION = 'Graph viewer';
  STAMP   = 'yyyy-mm-dd hh:nn';
var
  Started: TDateTime;
  Engines: TDateTime;
begin
  if pStarted = '' then
    Exit(Row(CAPTION, 'not found beside the plugin or the engine (the Graph window will not open)', dlWarn));
  if not FileAge(pStarted, Started) then Exit(Row(CAPTION, pStarted, dlOk));
  Result:= Row(CAPTION, pStarted + '   built ' + FormatDateTime(STAMP, Started), dlOk);
  if (pEngines = '') or SameText(pStarted, pEngines) or not FileAge(pEngines, Engines) or (Started >= Engines) then Exit;
  Result.Value:= Result.Value + '   OLDER than the one of the engine, built ' + FormatDateTime(STAMP, Engines) + ': copy ' + pEngines + ' over it';
  Result.Level:= dlWarn;
end;

end.
