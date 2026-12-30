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

/// <summary>The source files of the open modules.</summary>
/// <param name="pOnlyModified">True = those with unsaved changes only.</param>
/// <returns>Their full names.</returns>
/// <remarks>MAIN THREAD ONLY.</remarks>
function OpenSourceFiles(pOnlyModified: Boolean): TArray<string>;

/// <summary>Stamps the source files of every open module, and pAlso.</summary>
/// <param name="pAlso">Further files the run may change (a dry run's list, the active project file).</param>
/// <returns>The stamps ReloadAfterRun compares with.</returns>
/// <remarks>MAIN THREAD ONLY. Reads the files; takes what is on disk, not the buffers.</remarks>
function OpenFileStamps(const pAlso: TArray<string> = nil): TDiskStamps;  // dl:ok default-parameter@1f6e -- REVIEWED 2026-12-16 v1691 CYCAPPLY: package-internal; every caller is rebuilt with it

/// <summary>The files of every form, frame and data module the designer holds, changed or not.</summary>
/// <returns>One path per module; empty when none is open. A form shown as text is not one of them.</returns>
/// <remarks>MAIN THREAD ONLY. A parent form or a frame that the IDE loaded itself, for a form that is open, counts too. An error is
/// raised, not hidden: the caller must not take it for "none".</remarks>
function OpenFormFiles: TArray<string>;

/// <summary>Saves open files with unsaved changes before an engine run, after asking (Yes/No, default No).</summary>
/// <param name="pOnly">The files the run reads or rewrites; nil = every open file.</param>
/// <param name="pWhy">Why the run needs them on disk, one sentence (shown in the question).</param>
/// <returns>True when none of them was unsaved, or the user said Yes and every one was saved; False when the user
/// said No or a file stayed unsaved -- the caller then does not run.</returns>
/// <remarks>MAIN THREAD ONLY. Replaces the silent Save All of the 1.69 commands (1.70 data-safety row): an edit the
/// user has not chosen to save is never written behind his back.</remarks>
function SaveUnsavedAfterAsking(const pOnly: TArray<string>; const pWhy: string): Boolean;

/// <summary>Reloads an open editor of a file from disk, unless it holds unsaved changes.</summary>
/// <param name="pPath">The file; nothing happens when no editor holds it.</param>
/// <returns>True when a reload was queued.</returns>
/// <remarks>MAIN THREAD ONLY; deferred like ReloadAfterRun. 1.70 STALE-REPORT-TAB: a report written again into an open
/// tab showed the old text, because opening an open file only brings its tab to the front.</remarks>
function ReloadOpenFile(const pPath: string): Boolean;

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
  , System.UITypes
  , Vcl.Dialogs
  , ToolsAPI
  , DragLint.Plugin.Telemetry
  , DragLint.Plugin.MessageLoop
  , DragLint.Plugin.ThemeHook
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

{ Unsaved options of a project are in no editor, and a reload of the project drops them. }
function ModuleIsModified(const pModule: IOTAModule): Boolean;
var
  Project: IOTAProject;
begin
  Result:= Supports(pModule, IOTAProject, Project) and (Project.ProjectOptions <> nil) and Project.ProjectOptions.ModifiedState;
  if Result then Exit;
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

function OpenFormFiles: TArray<string>;
var
  MS: IOTAModuleServices;
  Designer: IOTAFormEditor;
begin
  Result:= nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, MS) then Exit;
  for var I: Integer:= 0 to MS.ModuleCount - 1 do
  begin
    var Module: IOTAModule:= MS.Modules[I];
    for var K: Integer:= 0 to Module.ModuleFileCount - 1 do
      if Supports(Module.ModuleFileEditors[K], IOTAFormEditor, Designer) then
      begin
        Result:= Result + [Module.FileName];
        Break;
      end;
  end;
end;

/// <summary>The open source files with unsaved changes.</summary>
/// <returns>Their paths; empty when every editor is saved.</returns>
/// <remarks>MAIN THREAD ONLY.</remarks>
function UnsavedOpenFiles: TArray<string>;
begin
  Result:= OpenSourceFiles(True);
end;

{ The unsaved ones of pOnly; nil = every open file with unsaved changes. }
function UnsavedAmong(const pOnly: TArray<string>): TArray<string>;
begin
  if pOnly = nil then Exit(UnsavedOpenFiles);
  Result:= nil;
  for var P in pOnly do
    if (P <> '') and BufferIsModified(P) then Result:= Result + [P];
end;

function SaveUnsavedAfterAsking(const pOnly: TArray<string>; const pWhy: string): Boolean;
begin
  var Unsaved: TArray<string>:= UnsavedAmong(pOnly);
  if Length(Unsaved) = 0 then Exit(True);
  if IdeMessageDlg(SaveFirstQuestion(Unsaved, pWhy), mtConfirmation, [mbYes, mbNo], 0, mbNo) <> mrYes then Exit(False);
  for var P in Unsaved do
    try
      var Module: IOTAModule:= ModuleOf(P);
      if Module <> nil then Module.Save(False, True);
    except
      on E: Exception do DLT(LOG_TOPIC, 'save failed: ' + P + ': ' + E.ClassName + ': ' + E.Message);
    end;
  Result:= Length(UnsavedAmong(Unsaved)) = 0;
end;

{ The deferred half. Only strings are captured: no OTAPI interface may outlive the callback. From the message loop, not a queued call:
  a reload paints the editor, and its minimap may wait for a thread that waits in the same queue. }
procedure QueueRefresh(const pPaths: TArray<string>);
begin
  var Paths: TArray<string>:= Copy(pPaths);
  RunInMessageLoop(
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
            { Nothing may be thrown into the IDE message loop. }
            on E: Exception do DLT(LOG_TOPIC, 'deferred Refresh failed: ' + P + ': ' + E.ClassName + ': ' + E.Message);
          end;
      finally
        Done.Free;
      end;
    end);
end;

function ReloadOpenFile(const pPath: string): Boolean;
begin
  Result:= False;
  try
    var Module: IOTAModule:= ModuleOf(pPath);
    Result:= (Module <> nil) and not ModuleIsModified(Module);
    if Result then QueueRefresh([pPath]);
  except
    on E: Exception do DLT(LOG_TOPIC, 'ReloadOpenFile failed: ' + pPath + ': ' + E.ClassName + ': ' + E.Message);
  end;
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
