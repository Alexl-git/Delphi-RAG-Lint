unit DragLint.Plugin.CodeMapsIde;

{ drag-lint 2.9 -- DragLint.Plugin.CodeMaps inside RAD Studio: the index of the active project and the drag-lint Chart window. }

interface

/// <summary>drag-lint > Reports > Maps of the project: the maps beside the index of the active project.</summary>
/// <param name="Sender">The menu item.</param>
/// <remarks>Main thread only; the engine runs in the background.</remarks>
procedure InvokeProjectMaps(Sender: TObject);

implementation

uses
  System.SysUtils,
  DRagLint.Index.Manifest,
  DragLint.Plugin.ChartFrame,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.ChartView,
  DragLint.Plugin.CodeMaps,
  DRagLint.Plugin.DbProbe,
  DragLint.Plugin.DbResolver,
  DragLint.Plugin.ExeResolver,
  DragLint.Plugin.Settings;

var
  GPages: TCodeMapPages = nil;

{ The index of the active project, not of the file in the editor; '' = none. }
function ActiveIndex: string;
var
  Claimants: TArray<string>;
begin
  Result:= '';
  var Project: string:= GetActiveProjectFilePath;
  if Project = '' then Exit;
  if ManifestDbForProject(Project, Result, Claimants) <> pdmUnique then Result:= PickProjectDb(Project, LoadSettings);
end;

procedure InvokeProjectMaps(Sender: TObject);
begin
  if GPages = nil then
  begin
    var Host: TCodeMapHost:= Default(TCodeMapHost);
    Host.Engine:= EngineExeOrEmpty;
    Host.Index:= ActiveIndex;
    Host.Show:=
      procedure(const pPage, pTitle: string; pMode: TChartTabMode)
      begin
        { a browser shows the page too, read only }
        if ChartPanelAvailable then ShowChartBundle(pPage, pTitle, pMode, '') else OpenPageInBrowser(pPage);
      end;
    GPages:= TCodeMapPages.Create(Host);
    SetChartCodeMapHandler(GPages.Click);
  end;
  GPages.ShowList;
end;

initialization

finalization
  SetChartCodeMapHandler(nil);
  FreeAndNil(GPages);

end.
