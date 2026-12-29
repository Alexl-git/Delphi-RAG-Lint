unit DragLint.Plugin.SaveNotifier;
{
  Background reindex on file save - Feature 3 of v0.23.

  Registers a TDragLintSaveNotifier (IOTAModuleNotifier) on every module
  opened in the IDE.  When AfterSave fires for a .pas/.dpr/.dpk/.inc/.dfm
  module and AutoReindexOnSave is enabled, queues on the plugin job queue:

    drag-lint.exe index --project "<dproj>" --db "<projdb>"

  or, with no unique project owner, the per-file fallback
    drag-lint.exe index "<file>" --db "<filedb>" --deep

  Both wait out an ide-release hold and coalesce (DragLint.Plugin.IndexJob).

  The project DB is the manifest's unique owner of the ACTIVE project
  (ManifestDbForProject); with none, the per-file fallback writes the DB the
  manifest says covers the saved file, or nothing.  GLastProjectDb (the last
  .dproj OPENED) is never a write target here -- see QueueReindexJob.

  Registration:
    Call RegisterSaveNotifierForModule(AModule) from FileNotification
    (ofnFileOpened) in TDragLintProjectNotifier for every source file.
    The notifier self-clears its module reference in Destroyed.
}

interface

uses
  System.SysUtils
  , System.Classes
  , System.Generics.Collections
  , ToolsAPI
  ;

type
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DragLint.Plugin.SaveNotifier.RegisterSaveNotifierForModule (DragLint.Plugin.SaveNotifier.pas)</para>
  /// <para>Used in units: DragLint.Plugin.SaveNotifier</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDragLintSaveNotifier = class(TInterfacedObject, IOTANotifier, IOTAModuleNotifier)
    private
      FModule       : IOTAModule;
      FNotifierIndex: Integer   ;
      { PLAN-lint-tree P4, tier 1. Returns False when no .dproj could be
        resolved, which is the caller's cue to fall back to the per-file job
        rather than silently leave the index stale. }
      /// <summary><!-- drag-lint:auto sum -->PLAN-lint-tree P4, tier 1. Returns False
      /// when no .dproj could be resolved, which is the caller's cue to fall back to the
      /// per-file job rather than silently leave the index stale.</summary>
      /// <param name="AExePath"><!-- drag-lint:auto type -->const string</param>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: QueueReindexJob(AExePath,
      /// '').</returns>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.AfterSave (DragLint.Plugin.SaveNotifier.pas)</para>
      /// <para>Calls: DragLint.Plugin.SaveNotifier.QueueReindexJob</para>
      /// <para>Directives: static</para>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.QueueReindexJob"/>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.AfterSave"/>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.BeforeSave"/>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.CheckOverwrite"/>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.Create"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      class function  EnqueueProjectReindex(const AExePath: string): Boolean; static;
    public
      /// <param name="AModule"><!-- drag-lint:auto type -->const IOTAModule</param>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Called from: DragLint.Plugin.SaveNotifier.RegisterSaveNotifierForModule (DragLint.Plugin.SaveNotifier.pas)</para>
      /// <para>constructor</para>
      /// <para>Reads: FNotifierIndex   Writes: FModule, FNotifierIndex</para>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.AfterSave"/>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.BeforeSave"/>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.CheckOverwrite"/>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.Destroyed"/>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.EnqueueProjectReindex"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      constructor Create(const AModule: IOTAModule);
      { IOTANotifier }
      /// <summary><!-- drag-lint:auto sum -->IOTANotifier</summary>
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Calls: DRagLint.Core.ThreadJoin.QueueOwned, DragLint.Plugin.DbResolver.ManifestDbForFile/1, DragLint.Plugin.ExeResolver.EngineExeOrEmpty, DragLint.Plugin.IndexJob.ChooseSaveReindex, DragLint.Plugin.SaveNotifier.IsDelphiSourceExt, DragLint.Plugin.SaveNotifier.QueueFileReindexJob, DragLint.Plugin.SaveNotifier.ShouldDebounceReindex, DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.EnqueueProjectReindex, DragLint.Plugin.Settings.LoadSettings, DragLint.Plugin.Telemetry.DLT (+7 more)</para>
      /// <para>Complexity: 15 (cyclomatic, outer body), 74 lines (full implementation)</para>
      /// <para>Reads: FModule</para>
      /// <para>Catches: Exception (empty); Exception (swallowed)</para>
      /// <seealso cref="DRagLint.Core.ThreadJoin.QueueOwned"/>
      /// <seealso cref="DragLint.Plugin.DbResolver.ManifestDbForFile"/>
      /// <seealso cref="DragLint.Plugin.ExeResolver.EngineExeOrEmpty"/>
      /// <seealso cref="DragLint.Plugin.IndexJob.ChooseSaveReindex"/>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.IsDelphiSourceExt"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure AfterSave;
      procedure BeforeSave;
      /// <remarks>
      /// <!-- drag-lint:auto BEGIN -->
      /// <para>Reads: FModule   Writes: FModule, FNotifierIndex</para>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.AfterSave"/>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.BeforeSave"/>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.CheckOverwrite"/>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.Create"/>
      /// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.EnqueueProjectReindex"/>
      /// <!-- drag-lint:auto END -->
      /// </remarks>
      procedure Destroyed;
      procedure Modified;
      { IOTAModuleNotifier }
      /// <summary><!-- drag-lint:auto sum -->IOTAModuleNotifier</summary>
      /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True.</returns>
      function CheckOverwrite: Boolean;
      procedure ModuleRenamed(const NewName: string);
  end;

/// <param name="AModule"><!-- drag-lint:auto type -->const IOTAModule</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.ProjectNotifier.TDragLintProjectNotifier.FileNotification (DragLint.Plugin.ProjectNotifier.pas)</para>
/// <para>Calls: DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.Create</para>
/// <seealso cref="DragLint.Plugin.SaveNotifier.TDragLintSaveNotifier.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RegisterSaveNotifierForModule(const AModule: IOTAModule);

{ v0.40: explicit teardown of every notifier we registered, so the
  IDE's module notifier lists don't end up holding interface pointers
  whose vtable lives in our BPL after the package unloads. Without this,
  any later access -- e.g., File > Exit > AllowSave -- AVs in @IntfCopy. }
/// <summary><!-- drag-lint:auto sum -->v0.40: explicit teardown of every notifier we
/// registered, so the IDE's module notifier lists don't end up holding interface pointers
/// whose vtable lives in our BPL after the package unloads. Without this, any later
/// access -- e.g., File &gt; Exit &gt; AllowSave -- AVs in @IntfCopy.</summary>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.SaveNotifier.finalization (DragLint.Plugin.SaveNotifier.pas), DragLint.Plugin.Wizard.TDragLintWizard.Destroyed (DragLint.Plugin.Wizard.pas)</para>
/// <para>Catches: Exception (empty)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure UnregisterAllSaveNotifiers;

{ v0.40: detach our notifier from a single module that the IDE is closing
  (called from ProjectNotifier on ofnFileClosing). Idempotent. }
/// <summary><!-- drag-lint:auto sum -->v0.40: detach our notifier from a single module
/// that the IDE is closing (called from ProjectNotifier on ofnFileClosing). Idempotent.</summary>
/// <param name="AModule"><!-- drag-lint:auto type -->const IOTAModule</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.ProjectNotifier.TDragLintProjectNotifier.FileNotification (DragLint.Plugin.ProjectNotifier.pas)</para>
/// <para>Catches: Exception (empty)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure UnregisterSaveNotifierForModule(const AModule: IOTAModule);

/// <summary>Queues an incremental reindex of the ACTIVE project and, when it
/// finishes, re-lints the active buffer so the Diagnostics panel shows findings
/// computed against the fresh index.</summary>
/// <param name="ATitle">Status-bar title for the job; '' keeps the default
/// 'Reindex &lt;project&gt;'.</param>
/// <returns>True when the reindex was queued. False when there is no active
/// project or the manifest names no UNIQUE owner DB for it (logged to the
/// telemetry channel) -- a re-lint is still requested, so the panel at least
/// reflects the buffer.</returns>
/// <remarks>
/// MAIN THREAD ONLY. Uses exactly the project file and DB the save
/// path uses (GetActiveProjectFilePath + ManifestDbForProject): pairing a
/// project with another project's DB would overwrite that DB with a foreign
/// closure, which GLastProjectDb did on 2026-10-16.
/// Coalesces with a pending save-triggered reindex of the same DB.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DragLint.Plugin.Editor.ReindexAfterRefactor (DragLint.Plugin.Editor.pas), DragLint.Plugin.StructureForm.EnqueueCycleFixApply (DragLint.Plugin.StructureForm.pas), DragLint.Plugin.StructureForm.EnqueueFixJob (DragLint.Plugin.StructureForm.pas), DragLint.Plugin.StructureForm.EnqueueVerbJob (DragLint.Plugin.StructureForm.pas), DragLint.Plugin.StructureForm.TDragLintStructureForm.RescanUnitClick (DragLint.Plugin.StructureForm.pas)</para>
/// <para>Calls: DragLint.Plugin.ExeResolver.EngineExeOrEmpty, DragLint.Plugin.LiveDiagnostics.RequestRelint, DragLint.Plugin.SaveNotifier.QueueReindexJob</para>
/// <para>Returns: QueueReindexJob(EngineExeOrEmpty, ATitle)</para>
/// <seealso cref="DragLint.Plugin.ExeResolver.EngineExeOrEmpty"/>
/// <seealso cref="DragLint.Plugin.LiveDiagnostics.RequestRelint"/>
/// <seealso cref="DragLint.Plugin.SaveNotifier.QueueReindexJob"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EnqueueReindexThenRelint(const ATitle: string): Boolean;

{ GLastProjectDb (the last .dproj OPENED) was REMOVED 2026-10-16: every write
  target is now DbResolver.ActiveProjectWriteDb -- the active project's unique
  manifest DB -- so no path can pair one project with another's index. }

  { v0.42: set by Editor.RegisterDragLintMenu to Editor.TriggerDiagnosticsOnSave.
  Called from AfterSave (when AutoDiagnosticsOnSave is on) so saving a file
  republishes its syntax/lint diagnostics. A hook avoids a SaveNotifier->Editor
  unit dependency (Editor already depends on SaveNotifier). }
var
  { v1.7: returns True when the request was actually sent (the LSP was up).
    The save path ignores it; the on-open path in EditViewNotifier uses it to
    retry a file it asked about too early. }
  GAfterSaveDiagHook: function(const AFile: string): Boolean = nil;

  { v0.47: set by Editor.RegisterDragLintMenu to Editor.TriggerCompileOnSave.
  Called from AfterSave (when AutoCompileOnSave is on) to kick off an
  out-of-process compile of the active project. }
var
  GAfterSaveCompileHook: procedure(const AFile: string) = nil;

  { PLAN-lint-tree P3/P5: set by Editor to FanOut.NotifyFanOutSave. A save
    resets the fan-out's discard back-off and forces a pending dependent
    compile. A HOOK rather than a direct call for the same reason as the two
    above -- Editor already uses SaveNotifier, so the arrow cannot point back. }
var
  GAfterSaveFanOutHook: procedure(const AFile: string) = nil;

implementation

uses
  DragLint.Plugin.Settings
  , Winapi.Windows
  , DragLint.Plugin.ExeResolver
  , { PLAN-lint-tree P4: tier 1 goes through the QUEUE, not a direct process spawn, so
      it is coalesced across a Save All and deferred while ide-release holds
      the engine for a build. }
    DragLint.Plugin.JobQueue
  , DragLint.Plugin.IndexJob
  , DragLint.Plugin.DbResolver
  , DragLint.Plugin.Telemetry
  , { RequestRelint once a reindex lands }
    DragLint.Plugin.LiveDiagnostics
  , DRagLint.Core.ThreadJoin { v1.63 SHUT2: QueueOwned / ForceQueueOwned (withdrawn at unload) }
  ;

{ ---- helpers ---- }

{ v0.42: per-file debounce. AfterSave can fire more than once for the same
  file in quick succession (Save All, designer + source both saving, IDE
  reentrancy). Reindexing the same file twice within a short window is wasted
  work, so we record the last reindex tick per file and skip a re-fire inside
  the window. Different files in a Save All each still reindex once -- they
  genuinely changed -- so the index stays fresh without a process storm. }
const
  REINDEX_DEBOUNCE_MS = 2000;

var
  GLastReindexTick: TDictionary<string, UInt64> = nil;

function ShouldDebounceReindex(const AFile: string): Boolean;
var
  Key : string  ;
  Last: UInt64  ;
  Now : UInt64  ;
begin
  Result:= False;
  if GLastReindexTick = nil then GLastReindexTick:= TDictionary<string, UInt64>.Create;
  Key:= LowerCase(AFile);
  Now:= GetTickCount64;
  if GLastReindexTick.TryGetValue(Key, Last) and (Now - Last < REINDEX_DEBOUNCE_MS) then Exit(True);
  GLastReindexTick.AddOrSetValue(Key, Now);
end;

const
  REINDEX_EXTS: array[0..4] of string = ( '.pas', '.dpr', '.dpk', '.inc', '.dfm');

function IsDelphiSourceExt(const AExt: string): Boolean;
var
  I       : Integer;
  LowerExt: string ;
begin
  LowerExt:= LowerCase(AExt);
  Result:= False;
  for I:= Low(REINDEX_EXTS) to High(REINDEX_EXTS) do
    if REINDEX_EXTS[I] = LowerExt then
    begin
      Result:= True;
      Break;
    end;
end;

{ ---- per-file fallback (deep review F6) ---- }

{ The fallback used to spawn a DETACHED process directly:
  index <file> --db <db> --deep, outside the queue -- the exact shape the tier-1
  comment below retired (no hold, no coalescing, no exit code), plus a
  copy into a fixed 1024-char stack buffer. It is a queue job now. The
  re-lint after it comes from GReindexDoneHook (fired for every jkReindex). }
procedure QueueFileReindexJob(const AExePath, AFilePath, ADbPath: string);
var
  Job: TDragLintJob;
begin
  Job:= BuildFileIndexJob(AExePath, AFilePath, ADbPath);
  Job.OnDone:=
    procedure(AExit: Integer; AOutput: string)
    begin
      if AExit <> 0 then
        DLT('reindex', Format('per-file fallback exit %d: %s', [AExit, AFilePath]));
    end;
  JobQueue.Enqueue(Job);
end; // procedure

{ ---- tier 1: the queued project reindex ---- }

{ PLAN-lint-tree P4. The save path used to fire a DETACHED per-file
  index <file> for every module the IDE saved. Three things were wrong with
  that, and the queue fixes all three at once:

    Save All on 30 units spawned 30 engines against one database. The queue
    coalesces on the DB, so it becomes one run.
    A detached spawn ignores the engine hold, so a save landing inside a build
    window either died mid-run or held the file the build was replacing.
    A per-FILE target cannot see a newly added unit's closure.

  NOT --rebuild: see the header of DragLint.Plugin.IndexJob for what that
  would do to the resident LSP. B0(c) measured the incremental form at 0.37 s
  for a no-op pass and 1.21 s for a one-file write, with two resident LSP
  children alive and no lock. }
{ The one place a reindex job is queued from this unit. No OnDone here: a save does
  not change the buffer hash, but JobQueue calls GReindexDoneHook (-> RequestRelint)
  after EVERY jkReindex job, so the re-lint is already guaranteed; an OnDone that
  also called RequestRelint re-linted twice (guard: run_indexjob_tests.ps1). }
{ THE DB COMES FROM THE ACTIVE PROJECT, never from GLastProjectDb (2026-10-16).
  GLastProjectDb is "the last .dproj OPENED", so with two projects in a group
  every save ran `index --project <active> --db <the other one's DB>`: the
  other DB was overwritten with this closure and the right one never refreshed.
  The manifest's exact project match is the same resolution refresh-findings
  uses; anything short of a unique owner is a refusal, logged, not a guess. }
function QueueReindexJob(const AExePath, ATitle: string): Boolean;
var
  ProjFile: string;
  DbPath  : string;
  Why     : string;
  Job     : TDragLintJob;
begin
  if AExePath = '' then
  begin
    DLT('reindex', 'NOT queued: ' + ENGINE_NOT_FOUND_MSG);
    Exit(False);
  end;
  DbPath:= ActiveProjectWriteDb(ProjFile, Why);
  if DbPath = '' then
  begin
    DLT('reindex', 'NOT queued: ' + Why);
    Exit(False);
  end;
  Job:= BuildProjectIndexJob(AExePath, ProjFile, DbPath, GetActivePlatformForLibrary);
  if ATitle <> '' then Job.Title:= ATitle;
  JobQueue.Enqueue(Job);
  Result:= True;
end;

class function TDragLintSaveNotifier.EnqueueProjectReindex(const AExePath: string): Boolean;
begin
  Result:= QueueReindexJob(AExePath, '');
end;

function EnqueueReindexThenRelint(const ATitle: string): Boolean;
begin
  Result:= QueueReindexJob(EngineExeOrEmpty, ATitle);
  if not Result then RequestRelint;
end;

{ ---- TDragLintSaveNotifier ---- }
{ Constructor defined further down (after registration tracker globals) }

procedure TDragLintSaveNotifier.AfterSave;
var
  FileName : string           ;
  FileExt  : string           ;
  DbPath   : string           ;
  ExePath  : string           ;
  Cfg      : TDragLintSettings;
  SavedFile: string           ;
  Queued   : Boolean          ;
begin
  { v0.40.3+: belt-and-suspenders try/except. The IDE's save flow (File >
    Save All) runs notifiers as part of a deep VCLFormDesigner / DocModul
    callchain. ANY exception propagating out of this method has been known
    to surface as a VCLFormDesigner AV at form-save time, even though the
    fault is actually here. Swallow everything; reindex is best-effort. }
  try
    if FModule = nil then Exit;

    Cfg:= LoadSettings;
    if not Cfg.AutoReindexOnSave then Exit;

    FileName:= FModule.FileName;
    FileExt:= ExtractFileExt(FileName);
    if not IsDelphiSourceExt(FileExt) then Exit;

    { v0.42: coalesce rapid re-fires for the same file. }
    if ShouldDebounceReindex(FileName) then Exit;

    { v0.86: shared resolver -- honors Cfg.ExePath if set, else Win64 default. }
    ExePath:= EngineExeOrEmpty;

    SavedFile:= FileName;

    { Tier 1. The per-file fallback (no active project, or no unique owner)
      targets the DB the manifest says covers the SAVED FILE -- never
      GLastProjectDb, which names whichever project was opened last and is
      exactly how a foreign DB got written. A single-file target cannot widen a
      scope; a file no section covers is skipped and logged rather than written
      somewhere it does not belong. The Messages pane is told only about a reindex
      that was really started. }
    Queued:= EnqueueProjectReindex(ExePath);
    if Queued then DbPath:= ''
    else DbPath:= ManifestDbForFile(SavedFile);
    case ChooseSaveReindex(Queued, DbPath) of
      sraFile   : QueueFileReindexJob(ExePath, SavedFile, DbPath);
      sraNone   : DLT('reindex', 'per-file fallback skipped: no manifest section covers ' + SavedFile);
    end;

    if ChooseSaveReindex(Queued, DbPath) <> sraNone then
      QueueOwned(
        procedure var Svc: IOTAMessageServices; begin try if Supports(BorlandIDEServices, IOTAMessageServices, Svc) then Svc.AddTitleMessage( Format('drag-lint: reindexing %s...',
                [ExtractFileName(SavedFile)])); except { swallow } end; end
      );
    { v0.42: republish diagnostics for the saved file (syntax errors + lint).
      The hook sends textDocument/didSave to the running LSP, which replies with
      publishDiagnostics -> markers. No-op if the LSP isn't running yet (the
      hook guards), so we never force a slow LSP init from the save path. }
    if Cfg.AutoDiagnosticsOnSave and Assigned(GAfterSaveDiagHook) then
    try GAfterSaveDiagHook(SavedFile); except end;

    { v0.47: out-of-process incremental compile of the active project -> surfaces
      real compiler errors (E2003 etc., which the tree-sitter lint cannot see)
      in the Diagnostics pane. Async; never blocks the save and cannot freeze
      the IDE the way in-process Error Insight can. }
    if Cfg.AutoCompileOnSave and Assigned(GAfterSaveCompileHook) then
    try GAfterSaveCompileHook(SavedFile); except end;

    { Tier 1 has just refreshed the index; tell the fan-out, which uses a save
      as its forcing trigger for tier 3 and as the reset for its back-off. }
    if Assigned(GAfterSaveFanOutHook) then
    try GAfterSaveFanOutHook(SavedFile); except on E: Exception do DLT('save', 'fan-out: ' + E.ClassName + ': ' + E.Message); end;
  except
    { Silent -- never propagate into the IDE save path. }
  end; // try
end; // procedure

procedure TDragLintSaveNotifier.BeforeSave;
begin
end;

{ Destroyed defined further down -- needs access to GRegistrations }

procedure TDragLintSaveNotifier.Modified;
begin
end;

function TDragLintSaveNotifier.CheckOverwrite: Boolean;
begin
  Result:= True;
end;

procedure TDragLintSaveNotifier.ModuleRenamed(const NewName: string);
begin
end;

{ ---- registration ---- }

type
  TSavedRegistration = record
    Module: IOTAModule;
    Index : Integer   ;
  end;

var
  GRegistrations: TList<TSavedRegistration> = nil;
  GRegLock      : TObject                   = nil                  ;

constructor TDragLintSaveNotifier.Create(const AModule: IOTAModule);
var
  Reg: TSavedRegistration;
begin
  inherited Create;
  FModule:= AModule;
  FNotifierIndex:= AModule.AddNotifier(Self);

  { Track for explicit teardown in UnregisterAllSaveNotifiers }
  if GRegistrations = nil then GRegistrations:= TList<TSavedRegistration>.Create;
  Reg.Module:= AModule;
  Reg.Index := FNotifierIndex;
  TMonitor.Enter(GRegLock);
  try
    GRegistrations.Add(Reg);
  finally
    TMonitor.Exit(GRegLock);
  end;
end; // constructor

procedure RegisterSaveNotifierForModule(const AModule: IOTAModule);
var
  Existing: TSavedRegistration;
begin
  if AModule = nil then Exit;

  { v0.40: dedupe -- if FileNotification fires twice for the same module
    (project reload, etc.), don't accumulate duplicate notifiers. }
  if (GRegistrations <> nil) and (GRegLock <> nil) then
  begin
    TMonitor.Enter(GRegLock);
    try
      for Existing in GRegistrations do
      begin
        if Existing.Module = AModule then Exit;
      end;
    finally
      TMonitor.Exit(GRegLock);
    end;
  end;

  TDragLintSaveNotifier.Create(AModule);
end; // procedure

procedure UnregisterAllSaveNotifiers;
var
  I  : Integer           ;
  Reg: TSavedRegistration;
begin
  if GRegistrations = nil then Exit;
  TMonitor.Enter(GRegLock);
  try
    for I:= GRegistrations.Count - 1 downto 0 do
    begin
      Reg:= GRegistrations[I];
      try
        if Reg.Module <> nil then Reg.Module.RemoveNotifier(Reg.Index);
      except
        { Swallow -- module may already be partially destroyed. The point
          is to detach our entry before the BPL unloads. }
      end;
    end;
    GRegistrations.Clear;
  finally
    TMonitor.Exit(GRegLock);
  end;
end; // procedure

procedure UnregisterSaveNotifierForModule(const AModule: IOTAModule);
var
  I  : Integer           ;
  Reg: TSavedRegistration;
begin
  if AModule = nil then Exit;
  if (GRegistrations = nil) or (GRegLock = nil) then Exit;
  TMonitor.Enter(GRegLock);
  try
    for I:= GRegistrations.Count - 1 downto 0 do
    begin
      Reg:= GRegistrations[I];
      if Reg.Module = AModule then
      begin
        try
          AModule.RemoveNotifier(Reg.Index);
        except
          { Swallow -- module is already on the way out }
        end;
        GRegistrations.Delete(I);
      end;
    end;
  finally
    TMonitor.Exit(GRegLock);
  end; // try
end; // procedure

procedure TDragLintSaveNotifier.Destroyed;
var
  I: Integer;
begin
  { Module is going away. Drop our tracking entry for it. }
  if (GRegistrations <> nil) and (GRegLock <> nil) then
  begin
    TMonitor.Enter(GRegLock);
    try
      for I:= GRegistrations.Count - 1 downto 0 do
        if GRegistrations[I].Module = FModule then
        begin
          GRegistrations.Delete(I);
          Break;
        end;
    finally
      TMonitor.Exit(GRegLock);
    end;
  end;

  FModule:= nil;
  FNotifierIndex:= -1;
end; // procedure

initialization
GRegLock:= TObject.Create;

finalization
UnregisterAllSaveNotifiers;
if GRegistrations   <> nil then FreeAndNil(GRegistrations  );
FreeAndNil(GRegLock        );
if GLastReindexTick <> nil then FreeAndNil(GLastReindexTick);

end.
