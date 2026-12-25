unit DragLint.Plugin.FontReportIde;  // dl:ok cycle-participant-unit@8c9c -- REVIEWED 2026-12-25 FONTIDE29: the menu unit uses it, and the shared dialog it shows uses the menu unit, as with every command unit

{ drag-lint 2.9 -- lane FONTIDE29: DragLint.Plugin.FontReport inside RAD Studio: the active project, the drag-lint Chart window, and
  the refactoring dialog that refuses a file with unsaved changes and reloads what was written. }

interface

/// <summary>drag-lint > Reports > Fonts of the project: every font of the active project with its places.</summary>
/// <param name="Sender">The menu item.</param>
/// <remarks>Main thread only; the engine runs in the background. The page is read from the files on disk, not from the editors.</remarks>
procedure InvokeProjectFonts(Sender: TObject);

implementation

uses
  System.SysUtils,
  DragLint.Plugin.ChartFrame,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.ChartView,
  DragLint.Plugin.DbResolver,
  DragLint.Plugin.ExeResolver,
  DragLint.Plugin.FontReport,
  DragLint.Plugin.RefactorDialogIde;  // dl:ok circular-uses@330d -- REVIEWED 2026-12-25 FONTIDE29: see the first line

var
  GPages: TFontPages = nil;

function Pages: TFontPages;
begin
  if GPages = nil then
  begin
    var Host: TFontPageHost:= Default(TFontPageHost);
    Host.Engine:= EngineExeOrEmpty;
    Host.Project:= GetActiveProjectFilePath;
    Host.Preview:= RunIdeRefactorDialog;
    Host.Show:=
      procedure(const pPage, pTitle: string; pMode: TChartTabMode)
      begin
        { a browser shows both pages too, but its buttons cannot reach the IDE }
        if ChartPanelAvailable then ShowChartBundle(pPage, pTitle, pMode, '') else OpenPageInBrowser(pPage);
      end;
    GPages:= TFontPages.Create(Host);
    SetChartFontHandlers(GPages.ChooseFont, GPages.ReplaceSelected);
  end;
  Result:= GPages;
end;

procedure InvokeProjectFonts(Sender: TObject);
begin
  Pages.ShowReport;
end;

initialization

finalization
  SetChartFontHandlers(nil, nil);
  FreeAndNil(GPages);

end.