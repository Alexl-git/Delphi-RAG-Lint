unit DragLint.Plugin.FormCheckIde;  // dl:ok cycle-participant-unit@eb35 -- REVIEWED 2026-12-27 FORM-V16: the menu unit uses it, and the shared dialog it shows uses the menu unit, as with every command unit

{ drag-lint 2.10 -- Form Check, lane FORM-V16: DragLint.Plugin.FormCheck inside RAD Studio: the form in front, its project, the drag-lint
  Chart window, the form designer, and the refactoring dialog that refuses a file with unsaved changes and loads what was written again. }

interface

/// <summary>drag-lint > Form Check > This form: what is wrong on the form in front, with a picture.</summary>
/// <param name="Sender">The menu item.</param>
/// <remarks>Main thread only; the engine runs in the background. It reads the file, so a form with unsaved changes is saved first, after
/// a question.</remarks>
procedure InvokeFormCheckThis(Sender: TObject);

/// <summary>drag-lint > Form Check > All forms of the project: the same for every form of the active project.</summary>
/// <param name="Sender">The menu item.</param>
/// <remarks>Main thread only. The page is read from the files on disk, not from the editors.</remarks>
procedure InvokeFormCheckAll(Sender: TObject);

/// <summary>drag-lint > Form Check > Realign preview: how cut texts can get room, each form before and after.</summary>
/// <param name="Sender">The menu item.</param>
/// <remarks>Main thread only. The form in front, or every form of the project when no form is in front. Only the button in the page
/// writes, after a question.</remarks>
procedure InvokeFormRealign(Sender: TObject);

implementation

uses
  System.SysUtils,
  ToolsAPI,
  DRagLint.Index.Manifest,
  DragLint.Plugin.ChartFrame,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.ChartView,
  DragLint.Plugin.DbResolver,
  DragLint.Plugin.ExeResolver,
  DragLint.Plugin.FontReportIde,  // dl:ok circular-uses@4d79 -- REVIEWED 2026-12-27 FORM-V16: the menu unit uses it, and the shared dialog it shows uses the menu unit, as with every command unit
  DragLint.Plugin.FormCheck,  // dl:unit DragLint.Plugin.FormCheck accepted -- the caption and the pages of one command travel together
  DragLint.Plugin.IndexJob,
  DragLint.Plugin.ModuleReload,
  DragLint.Plugin.RefactorDialogIde;

const
  DFM_EXT = '.dfm';
  PAS_EXT = '.pas';

var
  GPages: TFormCheckPages = nil;

{ The form file of the module in front, also when its unit is on screen. }
function CurrentForm: string;
var
  Services: IOTAModuleServices;
begin
  Result:= '';
  if not Supports(BorlandIDEServices, IOTAModuleServices, Services) then Exit;
  var Module: IOTAModule:= Services.CurrentModule;
  if Module = nil then Exit;
  Result:= ChangeFileExt(Module.FileName, DFM_EXT);
  if not FileExists(Result) then Result:= '';
end;

{ The active project when the form is one of its files or in no project; else the first project of the group that has it. }
function ProjectOf(pForm: string): string;
var
  Services: IOTAModuleServices;
  Owner: IOTAProject;
begin
  Result:= GetActiveProjectFilePath;
  if (pForm = '') or not Supports(BorlandIDEServices, IOTAModuleServices, Services) then Exit;
  var Module: IOTAModule:= Services.FindModule(ChangeFileExt(pForm, PAS_EXT));
  if Module = nil then Exit;
  var Other: string:= '';
  for var I: Integer:= 0 to Module.OwnerModuleCount - 1 do
    if Supports(Module.OwnerModules[I], IOTAProject, Owner) then
    begin
      if SameText(Owner.FileName, Result) then Exit;
      if Other = '' then Other:= Owner.FileName;
    end;
  if Other <> '' then Result:= Other;
end;

{ Only an index that belongs to this project alone is written, as after a save; IndexOfProject may answer another one to read. }
function RefreshOf(pProject: string): TIndexRefresh;
var
  Owner, Why: string;
  Claimants: TArray<string>;
begin
  Result:= Default(TIndexRefresh);
  var Match: TProjectDbMatch:= ManifestDbForProject(pProject, Owner, Claimants);
  var Db: string:= ReindexTargetDb(pProject, Match, Owner, Why);
  if (Db = '') or not FileExists(Db) then Exit;
  var Platform: string:= if SameText(pProject, GetActiveProjectFilePath) then GetActivePlatformForLibrary else '';
  Result.Db:= Db;
  Result.CmdLine:= BuildProjectIndexCmdLine(EngineExeOrEmpty, pProject, Db, Platform);
end;

function SaveFirst(pForm: string): Boolean;
begin
  Result:= SaveUnsavedAfterAsking([pForm], FORM_CHECK_MENU + ' reads the form from its file.');
end;

function Pages: TFormCheckPages;
begin
  if GPages = nil then
  begin
    var Host: TFormCheckHost:= Default(TFormCheckHost);
    Host.Engine:= EngineExeOrEmpty;
    Host.CurrentForm:= CurrentForm;
    Host.Project:= ProjectOf;
    Host.SaveFirst:= SaveFirst;
    Host.Preview:= RunIdeRefactorDialog;
    Host.OpenForms:= OpenFormFiles;
    Host.Index:= IndexOfProject;
    Host.Refresh:= RefreshOf;
    Host.ShowForm:= ShowFormInDesigner;
    Host.ShowText:= procedure(pFile: string; pLine: Integer) begin SendOpenSource(pFile, pLine); end;
    Host.Show:=
      procedure(const pPage, pTitle: string; pMode: TChartTabMode)
      begin
        { a browser shows the pages too, but its clicks cannot reach the IDE }
        if ChartPanelAvailable then ShowChartBundle(pPage, pTitle, pMode, '') else OpenPageInBrowser(pPage);
      end;
    GPages:= TFormCheckPages.Create(Host);
    SetChartFormHandlers(GPages.WriteRealign, GPages.ShowPlace);
  end;
  Result:= GPages;
end;

procedure InvokeFormCheckThis(Sender: TObject);
begin
  Pages.CheckForm;
end;

procedure InvokeFormCheckAll(Sender: TObject);
begin
  Pages.CheckProject;
end;

procedure InvokeFormRealign(Sender: TObject);
begin
  Pages.PreviewRealign;
end;

initialization

finalization
  SetChartFormHandlers(nil, nil);
  FreeAndNil(GPages);

end.