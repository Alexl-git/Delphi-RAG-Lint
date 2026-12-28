unit DragLint.Plugin.RulesOptionsPage;

{ Tools > Options > Third Party > drag-lint > Lint rules, and Settings > Lint rules of DL Console (OPTIONS311, 2.11).

  Both show the page of the dockable panel (DragLint.Plugin.LintOptionsFrame). It asks the engine for the rules, so it is
  built when the page is shown for the first time and not when the dialog or the program starts. The root streams from the
  DLPageFrame resource of DragLint.Plugin.OptionsFrames, as every page of this dialog. }

interface

uses
  System.Classes
  , Winapi.Messages
  , Vcl.Controls
  , DragLint.Plugin.Settings
  , DragLint.Plugin.OptionsFrames
  , DragLint.Plugin.LintOptionsFrame
  ;

const
  /// <summary>The page is on screen: build it and read the rules.</summary>
  WM_SHOW_RULES = WM_USER + 311;

type
  /// <summary>The list of all lint rules as a page of a settings window.</summary>
  /// <remarks>The rules are kept in drag-lint-lint.json of the active project, not in the registry. OK of the options dialog and
  /// "Save plugin settings" of DL Console write what was changed; Cancel of the dialog drops it. UI thread only.</remarks>
  TDLRulesOptionsPage = class(TDLPageFrame)
  private
    FPage : TLintOptionsFrame;
    FStale: Boolean; { the rules are to be read when the page is on screen }
    procedure CMShowingChanged(var pMessage: TMessage); message CM_SHOWINGCHANGED;
    procedure WMShowRules(var pMessage: TMessage); message WM_SHOW_RULES;
    procedure ShowRules;
  protected
    procedure BuildControls; override;
    procedure LoadControls; override;
    procedure SaveControls(var ASettings: TDragLintSettings); override;
  public
    /// <summary>Reads rules and settings again, at the latest when the page is shown. Unsaved changes stay as they are.</summary>
    procedure Load; override;
    /// <summary>Writes the changed rules; says why when that is not possible.</summary>
    procedure Save; override;
    /// <summary>For the OK button of the options dialog: writes the changed rules.</summary>
    /// <returns>False when they could not be written and the user wants to stay on the page.</returns>
    function MayClose: Boolean; override;
    /// <summary>The page with the rules; nil until it was shown once.</summary>
    property Page: TLintOptionsFrame read FPage;
  end;

implementation

uses
  Winapi.Windows
  , DragLint.Plugin.WindowFit
  ;

procedure TDLRulesOptionsPage.BuildControls;
begin
  { the frame has no window yet; see ShowRules }
end;

procedure TDLRulesOptionsPage.LoadControls;
begin
  { nothing of this page is in the registry }
end;

procedure TDLRulesOptionsPage.SaveControls(var ASettings: TDragLintSettings);
begin
  { nothing of this page is in the registry }
end;

procedure TDLRulesOptionsPage.Load;
begin
  FStale:= True;
  if Showing then PostMessage(Handle, WM_SHOW_RULES, 0, 0);
end;

procedure TDLRulesOptionsPage.CMShowingChanged(var pMessage: TMessage);
begin
  inherited;
  { posted: a form that is embedded while its parent is being shown stays hidden }
  if Showing and FStale then PostMessage(Handle, WM_SHOW_RULES, 0, 0);
end;

procedure TDLRulesOptionsPage.WMShowRules(var pMessage: TMessage);
begin
  if Showing and FStale then ShowRules;
end;

procedure TDLRulesOptionsPage.ShowRules;
begin
  FStale:= False;
  if FPage = nil then
  begin
    FPage:= TLintOptionsFrame.CreatePage(Self, Self, HostPPI(Self));
    EmbedForm(FPage, Self);
  end
  else if FPage.Dirty then Exit;
  FPage.ReloadCatalogAndConfig;
end;

procedure TDLRulesOptionsPage.Save;
begin
  if (FPage <> nil) and FPage.Dirty then FPage.Save;
end;

function TDLRulesOptionsPage.MayClose: Boolean;
begin
  Save;
  Result:= (FPage = nil) or not FPage.Dirty or AskUser('drag-lint: the changed lint rules were not saved. Close without them?');
  if Result and (FPage <> nil) then FPage.DropEdits;
end;

end.
