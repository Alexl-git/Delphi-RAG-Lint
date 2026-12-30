unit DragLint.Plugin.FontReportIde;  // dl:ok cycle-participant-unit@8c9c -- REVIEWED 2026-12-25 FONTIDE29: the menu unit uses it, and the shared dialog it shows uses the menu unit, as with every command unit

{ drag-lint 2.9 -- lane FONTIDE29: DragLint.Plugin.FontReport inside RAD Studio: the active project, the drag-lint Chart window, and
  the refactoring dialog that refuses a file with unsaved changes and reloads what was written. }

interface

/// <summary>drag-lint > Reports > Fonts of the project: every font of the active project with its places.</summary>
/// <param name="Sender">The menu item.</param>
/// <remarks>Main thread only; the engine runs in the background. The page is read from the files on disk, not from the editors.</remarks>
procedure InvokeProjectFonts(Sender: TObject);

/// <summary>drag-lint > Reports > Components of the project: the component classes on the forms of the active project.</summary>
/// <param name="Sender">The menu item.</param>
/// <remarks>As InvokeProjectFonts. A click on a component opens its form in the designer.</remarks>
procedure InvokeProjectComponents(Sender: TObject);

/// <summary>drag-lint > Reports > Program start: what the active program runs before Application.Run.</summary>
/// <param name="Sender">The menu item.</param>
procedure InvokeProgramStart(Sender: TObject);

/// <summary>drag-lint > Reports > Program end: what the active program runs after Application.Run returns.</summary>
/// <param name="Sender">The menu item.</param>
procedure InvokeProgramEnd(Sender: TObject);

/// <summary>The index of a project, not the one of the file in the editor.</summary>
/// <param name="pProject">The project file.</param>
/// <returns>Its path; '' = none.</returns>
function IndexOfProject(pProject: string): string;

/// <summary>Opens a form in the designer and selects one of its components.</summary>
/// <param name="pFormFile">The .dfm or .fmx file.</param>
/// <param name="pComponent">The component; '' or a name the form does not have selects nothing.</param>
/// <returns>False for a form file without its unit, and while RAD Studio shows the form as text.</returns>
/// <remarks>Main thread only, and not from inside TThread.Queue or Synchronize: it opens an editor.</remarks>
function ShowFormInDesigner(pFormFile, pComponent: string): Boolean;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  DragLint.Plugin.ChartFrame,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.ChartView,
  DRagLint.Plugin.DbProbe,
  DragLint.Plugin.DbResolver,
  DragLint.Plugin.ExeResolver,
  DragLint.Plugin.FontReport,
  DragLint.Plugin.ModuleReload,
  DragLint.Plugin.Settings,
  DRagLint.Index.Manifest,
  DragLint.Plugin.RefactorDialogIde;  // dl:ok circular-uses@330d -- REVIEWED 2026-12-25 FONTIDE29: see the first line

var
  GPages: TFontPages = nil;

function IndexOfProject(pProject: string): string;
var
  Claimants: TArray<string>;
begin
  if ManifestDbForProject(pProject, Result, Claimants) <> pdmUnique then Result:= PickProjectDb(pProject, LoadSettings);
end;

function ShowFormInDesigner(pFormFile, pComponent: string): Boolean;
var
  Services: IOTAModuleServices;
  Designer: IOTAFormEditor;
begin
  Result:= False;
  var UnitFile: string:= ChangeFileExt(pFormFile, '.pas');
  if not FileExists(UnitFile) or not Supports(BorlandIDEServices, IOTAModuleServices, Services) then Exit;
  var Module: IOTAModule:= Services.OpenModule(UnitFile);
  if Module = nil then Exit;
  for var I: Integer:= 0 to Module.ModuleFileCount - 1 do
    if Supports(Module.ModuleFileEditors[I], IOTAFormEditor, Designer) then
    begin
      Designer.Show;
      var Component: IOTAComponent:= if pComponent <> '' then Designer.FindComponent(pComponent) else nil;
      if Component <> nil then Component.Select(False);
      Exit(True);
    end;
end;

function Pages: TFontPages;
begin
  if GPages = nil then
  begin
    var Host: TFontPageHost:= Default(TFontPageHost);
    Host.Engine:= EngineExeOrEmpty;
    Host.Project:= GetActiveProjectFilePath;
    Host.Preview:= RunIdeRefactorDialog;
    Host.OpenForms:= OpenFormFiles;
    Host.Index:= IndexOfProject;
    Host.ShowForm:= ShowFormInDesigner;
    Host.Show:=
      procedure(const pPage, pTitle: string; pMode: TChartTabMode)
      begin
        { a browser shows both pages too, but its buttons cannot reach the IDE }
        if ChartPanelAvailable then ShowChartBundle(pPage, pTitle, pMode, '') else OpenPageInBrowser(pPage);
      end;
    GPages:= TFontPages.Create(Host);
    SetChartFontHandlers(GPages.ChooseFont, GPages.ReplaceSelected, GPages.ShowPlace);
  end;
  Result:= GPages;
end;

procedure InvokeProjectFonts(Sender: TObject);
begin
  Pages.ShowReport;
end;

procedure InvokeProjectComponents(Sender: TObject);
begin
  Pages.ShowComponents;
end;

procedure InvokeProgramStart(Sender: TObject);
begin
  Pages.ShowRunOrder('start');
end;

procedure InvokeProgramEnd(Sender: TObject);
begin
  Pages.ShowRunOrder('end');
end;

initialization

finalization
  SetChartFontHandlers(nil, nil, nil);
  FreeAndNil(GPages);

end.