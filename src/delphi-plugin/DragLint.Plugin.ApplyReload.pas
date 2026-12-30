unit DragLint.Plugin.ApplyReload;

{ What an engine run that writes source files means for the editor (1.69.1).

  A run can write files and still end with an exit code other than 0: a cycle
  fix that was written but not verified, a fix that applied some of its edits.
  The commands reloaded the open editors only after exit 0, so the old text
  stayed in the tab and the next save undid the fix. The exit code is therefore
  not asked here: what changed ON DISK during the run is reloaded.

  A buffer with unsaved changes is never reloaded; KeptNote tells the user.

  No VCL and no ToolsAPI here (DLTester area v1691cycapply pins it); the IDE half
  is DragLint.Plugin.ModuleReload. }

interface

type
  /// <summary>One file and what it held when it was stamped.</summary>
  TDiskStamp = record
    /// <summary>The file's path as it was given.</summary>
    Path: string;
    /// <summary>Hash of its content; '' when it did not exist or could not be read.</summary>
    Content: string;
  end;

  /// <summary>The state of a set of files before a run.</summary>
  TDiskStamps = TArray<TDiskStamp>;

  /// <summary>Asks whether an open editor of a file holds unsaved changes.</summary>
  TIsModified = reference to function(const pPath: string): Boolean;

  /// <summary>What to do with the files a run changed.</summary>
  TReloadPlan = record
    /// <summary>Files to reload from disk (no unsaved changes).</summary>
    Reload: TArray<string>;
    /// <summary>Files whose editor has unsaved changes: left alone, named in KeptNote.</summary>
    Keep: TArray<string>;
    /// <summary>Whether the run changed any file at all.</summary>
    /// <returns>True when Reload or Keep names a file.</returns>
    function Any: Boolean;
  end;

/// <summary>Records the content of files before a run.</summary>
/// <param name="pPaths">Files; a repeated path (any case) and '' are dropped. A missing file is recorded as missing.</param>
/// <returns>One stamp per distinct path, in the order given.</returns>
function StampFiles(const pPaths: TArray<string>): TDiskStamps;

/// <summary>The stamped files whose content differs now: changed, created or deleted since StampFiles.</summary>
/// <param name="pBefore">The stamps taken before the run.</param>
/// <returns>Their paths, in stamp order. A file written back with the same content (a rollback) is not named.</returns>
function ChangedSince(const pBefore: TDiskStamps): TArray<string>;  // dl:ok unused-public-symbol@4ff9 -- REVIEWED 2026-12-16 v1691 CYCAPPLY: called by DLTester area v1691cycapply, which is not a member of this project

/// <summary>Splits what a run changed into files to reload and files to leave alone.</summary>
/// <param name="pBefore">The stamps taken before the run.</param>
/// <param name="pWritten">Files the engine says it wrote; one that was not stamped counts as changed.</param>
/// <param name="pIsModified">Whether a file's editor has unsaved changes.</param>
/// <returns>The plan. The run's exit code is not a parameter on purpose: files are written by runs that end with 1 too.</returns>
function PlanReload(const pBefore: TDiskStamps; const pWritten: TArray<string>; const pIsModified: TIsModified): TReloadPlan;

/// <summary>The first file with unsaved changes.</summary>
/// <param name="pPaths">The files a run is about to change.</param>
/// <param name="pIsModified">Whether a file's editor has unsaved changes.</param>
/// <returns>Its path; '' when every one is saved or not open.</returns>
function FirstUnsaved(const pPaths: TArray<string>; const pIsModified: TIsModified): string;

/// <summary>What the user must know about the editors that were not reloaded.</summary>
/// <param name="pKeep">TReloadPlan.Keep.</param>
/// <returns>One line naming the files; '' when there are none.</returns>
function KeptNote(const pKeep: TArray<string>): string;

/// <summary>Why a run that rewrites files on disk is not started now.</summary>
/// <param name="pWhat">The command, as the user knows it ('Rename', 'Extract Constant').</param>
/// <param name="pTargets">The files the run is about to rewrite.</param>
/// <param name="pIsModified">Whether a file's editor has unsaved changes.</param>
/// <returns>'&lt;what&gt; not run -- &lt;file&gt; has unsaved changes; save it first ...' for the first unsaved target;
/// '' when every target is saved or not open.</returns>
/// <remarks>Pure. The run reads and rewrites the file on disk; the editor keeps its own text, is not reloaded
/// (PlanReload keeps it) and its next save would undo the run there (1.70 row: Rename did exactly that).</remarks>
function UnsavedTargetRefusal(const pWhat: string; const pTargets: TArray<string>; const pIsModified: TIsModified): string;

/// <summary>The Yes/No question asked before an engine run while open files hold unsaved changes.</summary>
/// <param name="pUnsaved">The files with unsaved changes.</param>
/// <param name="pWhy">Why the run needs them on disk, one sentence.</param>
/// <returns>The question, naming the count and the first file; '' when pUnsaved is empty.</returns>
/// <remarks>Pure. The IDE half (ModuleReload.SaveUnsavedAfterAsking) asks it; nothing is saved without a Yes.</remarks>
function SaveFirstQuestion(const pUnsaved: TArray<string>; const pWhy: string): string;

/// <summary>Is a file one of the report outputs the plugin writes and opens (%TEMP%\drag-lint-*.txt and the like)?</summary>
/// <param name="pPath">The file about to be opened.</param>
/// <param name="pTempDir">The temp folder (TPath.GetTempPath); a trailing backslash is optional.</param>
/// <returns>True when pPath lies directly in pTempDir (any case); False for '' and anything else.</returns>
/// <remarks>Pure. 1.70 STALE-REPORT-TAB: such a tab is reloaded when the report runs again; a source tab never is.</remarks>
function IsReportOutputFile(const pPath, pTempDir: string): Boolean;

implementation

uses
  System.SysUtils
  , System.Classes
  , System.Hash
  ;

function TReloadPlan.Any: Boolean;
begin
  Result:= (Length(Reload) > 0) or (Length(Keep) > 0);
end;

{ '' for a missing file and for one another process holds exclusively. }
function ContentOf(const pPath: string): string;
begin
  Result:= '';
  if not FileExists(pPath) then Exit;
  try
    Result:= THashMD5.GetHashStringFromFile(pPath);
  except
    on EStreamError do Result:= '';
  end;
end;

function HoldsPath(const pStamps: TDiskStamps; const pPath: string): Boolean;
begin
  Result:= False;
  for var S in pStamps do
    if SameText(S.Path, pPath) then Exit(True);
end;

function StampFiles(const pPaths: TArray<string>): TDiskStamps;
var
  Stamp: TDiskStamp;
begin
  Result:= nil;
  for var P in pPaths do
  begin
    if (P = '') or HoldsPath(Result, P) then Continue;
    Stamp.Path   := P;
    Stamp.Content:= ContentOf(P);
    Result:= Result + [Stamp];
  end;
end;

function ChangedSince(const pBefore: TDiskStamps): TArray<string>;
begin
  Result:= nil;
  for var S in pBefore do
    if ContentOf(S.Path) <> S.Content then Result:= Result + [S.Path];
end;

function PlanReload(const pBefore: TDiskStamps; const pWritten: TArray<string>; const pIsModified: TIsModified): TReloadPlan;
begin
  Result:= Default(TReloadPlan);
  var Changed: TArray<string>:= ChangedSince(pBefore);
  for var W in pWritten do
    if (W <> '') and not HoldsPath(pBefore, W) then Changed:= Changed + [W];
  for var P in Changed do
    if not FileExists(P) then Continue { renamed or deleted by the run: a reload would raise }
    else if pIsModified(P) then Result.Keep:= Result.Keep + [P]
    else Result.Reload:= Result.Reload + [P];
end;

function FirstUnsaved(const pPaths: TArray<string>; const pIsModified: TIsModified): string;
begin
  Result:= '';
  for var P in pPaths do
    if (P <> '') and pIsModified(P) then Exit(P);
end;

function KeptNote(const pKeep: TArray<string>): string;
var
  Names: TArray<string>;
begin
  if Length(pKeep) = 0 then Exit('');
  Names:= nil;
  for var P in pKeep do Names:= Names + [ExtractFileName(P)];
  Result:= string.Join(', ', Names) + ': changed on disk during the run, but NOT reloaded because the editor has unsaved changes. ' +
    'Saving the editor overwrites what was written; close it without saving to get the file on disk.';
end;

function UnsavedTargetRefusal(const pWhat: string; const pTargets: TArray<string>; const pIsModified: TIsModified): string;
begin
  var Unsaved: string:= FirstUnsaved(pTargets, pIsModified);
  Result:= if Unsaved = '' then ''
           else pWhat + ' not run -- ' + ExtractFileName(Unsaved) +
             ' has unsaved changes; save it first (the command rewrites it on disk, and saving the editor afterwards would undo it).';
end;

function SaveFirstQuestion(const pUnsaved: TArray<string>; const pWhy: string): string;
begin
  if Length(pUnsaved) = 0 then Exit('');
  Result:= Format('%d open file(s) have unsaved changes (%s%s).', [Length(pUnsaved), ExtractFileName(pUnsaved[0]),
    if Length(pUnsaved) > 1 then ', ...' else '']) + sLineBreak + pWhy + ' Save them and continue?';
end;

function IsReportOutputFile(const pPath, pTempDir: string): Boolean;
begin
  Result:= (pPath <> '') and (pTempDir <> '') and
    SameText(IncludeTrailingPathDelimiter(ExtractFilePath(pPath)), IncludeTrailingPathDelimiter(pTempDir));
end;

end.