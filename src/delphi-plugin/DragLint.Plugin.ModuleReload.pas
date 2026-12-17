unit DragLint.Plugin.ModuleReload;

{ The IDE half of DragLint.Plugin.ApplyReload (1.69.1): the one way a command that
  runs an engine verb which writes source files brings the open editors up to date.

    Before:= OpenFileStamps;      (after any save, before the run)
    ... the run ...
    ReloadAfterRun(Before);       (whatever its exit code) }

interface

uses
  DragLint.Plugin.ApplyReload;

/// <summary>Does any editor of a file hold unsaved changes?</summary>
/// <param name="pPath">The file; a .dfm is looked up through its unit too.</param>
/// <returns>True when its module is open and one of its editors is modified.</returns>
/// <remarks>MAIN THREAD ONLY.</remarks>
function BufferIsModified(const pPath: string): Boolean;

/// <summary>Stamps the source files of every open module, and pAlso.</summary>
/// <param name="pAlso">Further files the run may change (a dry run's list, the active project file).</param>
/// <returns>The stamps ReloadAfterRun compares with.</returns>
/// <remarks>MAIN THREAD ONLY. Reads the files; takes what is on disk, not the buffers.</remarks>
function OpenFileStamps(const pAlso: TArray<string> = nil): TDiskStamps;  // dl:ok default-parameter@1f6e -- REVIEWED 2026-12-16 v1691 CYCAPPLY: package-internal; every caller is rebuilt with it

/// <summary>The open source files with unsaved changes.</summary>
/// <returns>Their paths; empty when every editor is saved.</returns>
/// <remarks>MAIN THREAD ONLY.</remarks>
function UnsavedOpenFiles: TArray<string>;

/// <summary>Reloads every open editor whose file the run changed on disk.</summary>
/// <param name="pBefore">OpenFileStamps taken before the run.</param>
/// <param name="pWritten">Files the engine names as written.</param>
/// <returns>What changed. Keep names the editors left alone because they hold unsaved changes; they are also
/// reported in the Messages pane.</returns>
/// <remarks>MAIN THREAD ONLY. The reload is deferred until the current callback has returned: refreshing a module
/// from inside a control's own dispatch left a dangling TEditSource and closed the tab (Keyboard.pas, Extract
/// Method). An editor that was modified in between is not reloaded.</remarks>
function ReloadAfterRun(const pBefore: TDiskStamps; const pWritten: TArray<string> = nil): TReloadPlan;  // dl:ok default-parameter@34be -- REVIEWED 2026-12-16 v1691 CYCAPPLY: package-internal; every caller is rebuilt with it

implementation

uses
  System.SysUtils
  , System.Classes
  , ToolsAPI
  , DragLint.Plugin.Telemetry
  , DRagLint.Core.ThreadJoin
  ;

const
  LOG_TOPIC = 'reload';
  DFM_EXT   = '.dfm';
  PAS_EXT   = '.pas';
  SOURCE_EXTS: array[0..5] of string = (PAS_EXT, DFM_EXT, '.fmx', '.inc', '.dpr', '.dpk');

function ModuleOf(const pPath: string): IOTAModule;
var
  MS: IOTAModuleServices;
begin
  Result:= nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, MS) then Exit;
  Result:= MS.FindModule(pPath);
  if (Result = nil) and SameText(ExtractFileExt(pPath), DFM_EXT) then Result:= MS.FindModule(ChangeFileExt(pPath, PAS_EXT));
end;

function ModuleIsModified(const pModule: IOTAModule): Boolean;
begin
  Result:= False;
  for var I: Integer:= 0 to pModule.ModuleFileCount - 1 do
    if (pModule.ModuleFileEditors[I] <> nil) and pModule.ModuleFileEditors[I].Modified then Exit(True);
end;

function BufferIsModified(const pPath: string): Boolean;
begin
  Result:= False;
  try
    var Module: IOTAModule:= ModuleOf(pPath);
    Result:= (Module <> nil) and ModuleIsModified(Module);
  except
    on E: Exception do DLT(LOG_TOPIC, 'BufferIsModified failed: ' + E.ClassName + ': ' + E.Message);
  end;
end;

function IsSource(const pPath: string): Boolean;
begin
  Result:= False;
  for var Ext in SOURCE_EXTS do
    if SameText(ExtractFileExt(pPath), Ext) then Exit(True);
end;

{ The source files of the open modules; pOnlyModified = those with unsaved changes. }
function OpenSourceFiles(pOnlyModified: Boolean): TArray<string>;
var
  MS: IOTAModuleServices;
begin
  Result:= nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, MS) then Exit;
  for var I: Integer:= 0 to MS.ModuleCount - 1 do
    try
      var Module: IOTAModule:= MS.Modules[I];
      for var K: Integer:= 0 to Module.ModuleFileCount - 1 do
      begin
        var Ed: IOTAEditor:= Module.ModuleFileEditors[K];
        if (Ed <> nil) and IsSource(Ed.FileName) and (Ed.Modified or not pOnlyModified) then Result:= Result + [Ed.FileName];
      end;
    except
      on E: Exception do DLT(LOG_TOPIC, 'module list failed: ' + E.ClassName + ': ' + E.Message);
    end;
end;

function OpenFileStamps(const pAlso: TArray<string>): TDiskStamps;
begin
  Result:= StampFiles(OpenSourceFiles(False) + pAlso);
end;

function UnsavedOpenFiles: TArray<string>;
begin
  Result:= OpenSourceFiles(True);
end;

{ The deferred half. Only strings are captured: no OTAPI interface may outlive the callback. }
procedure QueueRefresh(const pPaths: TArray<string>);
begin
  var Paths: TArray<string>:= Copy(pPaths);
  ForceQueueOwned(
    procedure
    var
      Done: TStringList;
    begin
      Done:= TStringList.Create;
      try
        for var P in Paths do
          try
            var Module: IOTAModule:= ModuleOf(P);
            { a form's .pas and .dfm are one module: one reload }
            if (Module = nil) or (Done.IndexOf(Module.FileName) >= 0) then Continue;
            Done.Add(Module.FileName);
            if ModuleIsModified(Module) then DLT(LOG_TOPIC, 'not reloaded, modified meanwhile: ' + P)
            else Module.Refresh(True);
          except
            { A queued proc must never throw into the IDE message loop. }
            on E: Exception do DLT(LOG_TOPIC, 'deferred Refresh failed: ' + P + ': ' + E.ClassName + ': ' + E.Message);
          end;
      finally
        Done.Free;
      end;
    end);
end;

function ReloadAfterRun(const pBefore: TDiskStamps; const pWritten: TArray<string>): TReloadPlan;
var
  Msg: IOTAMessageServices;
begin
  Result:= PlanReload(pBefore, pWritten, BufferIsModified);
  if Length(Result.Reload) > 0 then QueueRefresh(Result.Reload);
  if Length(Result.Keep) = 0 then Exit;
  DLT(LOG_TOPIC, KeptNote(Result.Keep));
  if Supports(BorlandIDEServices, IOTAMessageServices, Msg) then Msg.AddTitleMessage('drag-lint: ' + KeptNote(Result.Keep));
end;

end.