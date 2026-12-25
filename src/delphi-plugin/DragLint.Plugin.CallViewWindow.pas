unit DragLint.Plugin.CallViewWindow;

/// <summary>The dockable "drag-lint Callers" window of RAD Studio: hosts the callers view (DragLint.Plugin.CallViewPanel) and tells it
/// where the caret is.</summary>
/// <remarks>Main thread only. The view asks the plugin's language server in the background; the editor never waits for it.</remarks>

interface

uses
  DragLint.Plugin.CallViewLsp
  ;

/// <summary>Opens the window or brings it to the front.</summary>
procedure ShowDragLintCallView;

/// <summary>Registers the window at plugin start, so that the IDE can restore it with a saved desktop. Idempotent.</summary>
/// <param name="pClient">Returns the plugin's language server client; handed in, so that this unit does not need the editor unit.</param>
procedure RegisterDragLintCallView(const pClient: TCallViewClientFunc);

/// <summary>Ends the view and unregisters the window. Idempotent.</summary>
procedure UnregisterDragLintCallView;

implementation

uses
  System.Classes
  , System.IniFiles
  , System.SysUtils
  , Vcl.ActnList
  , Vcl.ComCtrls
  , Vcl.Forms
  , Vcl.Graphics
  , Vcl.ImgList
  , Vcl.Menus
  , DesignIntf  { TEditState / TEditAction }
  , ToolsAPI
  , DRagLint.Core.EngineHold
  , DragLint.Plugin.CallView
  , DragLint.Plugin.CallViewPanel
  , DragLint.Plugin.HoverForm
  , DragLint.Plugin.LspClient
  , DragLint.Plugin.Theme
  ;

{ TCustomFrame.Create needs the resource, also for a frame that builds its controls itself }
{$R *.dfm}

type
  TDragLintCallViewFrame = class(TCustomFrame)
  private
    FPanel: TCallViewPanel;
    FThemed: Boolean;
    procedure ReportCaret(Sender: TObject);
    procedure ApplyColours;
    procedure ThemeOnce;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure EndView;
  end;

  TDragLintCallViewDockable = class(TInterfacedObject, INTACustomDockableForm)
  public
    function GetCaption: string;
    function GetIdentifier: string;
    function GetFrameClass: TCustomFrameClass;
    procedure FrameCreated(AFrame: TCustomFrame);
    function GetMenuActionList: TCustomActionList;
    function GetMenuImageList: TCustomImageList;
    procedure CustomizePopupMenu(APopupMenu: TPopupMenu);
    function GetToolBarActionList: TCustomActionList;
    function GetToolBarImageList: TCustomImageList;
    procedure CustomizeToolBar(AToolBar: TToolBar);
    procedure SaveWindowState(ADesktop: TCustomIniFile; const ASection: string; AIsProject: Boolean);
    procedure LoadWindowState(ADesktop: TCustomIniFile; const ASection: string);
    function GetEditState: TEditState;
    function EditAction(AAction: TEditAction): Boolean;
  end;

  TCallViewFormWatch = class(TComponent)
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  end;

const
  CALLVIEW_IDENTIFIER = 'DragLintCallViewDockable';
  CALLVIEW_CAPTION = 'drag-lint Callers';

var
  GDockable: INTACustomDockableForm = nil;
  GForm: TCustomForm = nil;
  GRegistered: Boolean = False;
  GClient: TCallViewClientFunc = nil;
  GWatch: TCallViewFormWatch = nil;
  GFrame: TDragLintCallViewFrame = nil;  // dl:ok global-form-variable@1fd6 -- REVIEWED 2026-12-25 a weak pointer to the IDE-owned frame, set and cleared by the frame itself

function WhyNoEngine: string;
begin
  var SecondsLeft: Integer;
  Result:= if EngineIsHeld(SecondsLeft) then EngineHoldNote(SecondsLeft) else 'The engine is starting ...';
end;

constructor TDragLintCallViewFrame.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  var Engine: ICallViewEngine:= TCallViewLspEngine.Create(
    function: TDragLintLspClient
    begin
      Result:= if Assigned(GClient) then GClient() else nil;
    end, WhyNoEngine);
  FPanel:= TCallViewPanel.CreateIn(Self, Engine);
  FPanel.OnPoll:= ReportCaret;
  FPanel.OnOpen:= procedure(const pFile: string; pLine: Integer)
    begin
      OpenSourceAt(pFile, pLine);
    end;
  GFrame:= Self;
end;

destructor TDragLintCallViewFrame.Destroy;
begin
  if GFrame = Self then
    GFrame:= nil;
  inherited Destroy;
end;

procedure TDragLintCallViewFrame.EndView;
begin
  FreeAndNil(FPanel);
end;

procedure TDragLintCallViewFrame.ApplyColours;
begin
  if Assigned(FPanel) then
    FPanel.SetColours(ThemedColor(clBtnFace), ThemedColor(clWindow), ThemedColor(clWindowText));
end;

{ The frame has its window only after it was created, so the theme comes with the first poll. The nearest form is the dockable
  window itself, also when it is docked; the topmost one would be the IDE. }
procedure TDragLintCallViewFrame.ThemeOnce;
begin
  if FThemed then
    Exit;
  FThemed:= True;
  var Host:= GetParentForm(Self, False);
  if not Assigned(Host) then
    Exit;
  ApplyIdeTheme(Host, nil);
  ApplyColours;
  OnIdeThemeChanged(Host, procedure
    begin
      if Assigned(GFrame) then
        GFrame.ApplyColours;
    end);
end;

function IsSource(const pFile: string): Boolean;
begin
  var Extension:= ExtractFileExt(pFile).ToLower;
  Result:= (Extension = '.pas') or (Extension = '.dpr') or (Extension = '.dpk') or (Extension = '.inc');
end;

procedure TDragLintCallViewFrame.ReportCaret(Sender: TObject);
begin
  ThemeOnce;
  var Editor: IOTAEditorServices;
  if not Supports(BorlandIDEServices, IOTAEditorServices, Editor) or (not Assigned(Editor.TopView)) or (not Assigned(Editor.TopView.Buffer)) then
    Exit;
  var View:= Editor.TopView;
  if IsSource(View.Buffer.FileName) then
    FPanel.Session.MoveTo(View.Buffer.FileName, View.CursorPos.Line, View.CursorPos.Col);
end;

procedure TCallViewFormWatch.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited Notification(AComponent, AOperation);
  if (AOperation = opRemove) and (AComponent = GForm) then
    GForm:= nil;
end;

{ ---- INTACustomDockableForm ---- }

function TDragLintCallViewDockable.GetCaption: string;
begin
  Result:= CALLVIEW_CAPTION;
end;

function TDragLintCallViewDockable.GetIdentifier: string;
begin
  Result:= CALLVIEW_IDENTIFIER;
end;

function TDragLintCallViewDockable.GetFrameClass: TCustomFrameClass;
begin
  Result:= TDragLintCallViewFrame;
end;

procedure TDragLintCallViewDockable.FrameCreated(AFrame: TCustomFrame);  // dl:ok empty-procedure-body@e685 -- REVIEWED 2026-12-25 INTACustomDockableForm member this window does not use
begin
end;

function TDragLintCallViewDockable.GetMenuActionList: TCustomActionList;
begin
  Result:= nil;
end;

function TDragLintCallViewDockable.GetMenuImageList: TCustomImageList;
begin
  Result:= nil;
end;

procedure TDragLintCallViewDockable.CustomizePopupMenu(APopupMenu: TPopupMenu);  // dl:ok empty-procedure-body@2193 -- REVIEWED 2026-12-25 INTACustomDockableForm member this window does not use
begin
end;

function TDragLintCallViewDockable.GetToolBarActionList: TCustomActionList;
begin
  Result:= nil;
end;

function TDragLintCallViewDockable.GetToolBarImageList: TCustomImageList;
begin
  Result:= nil;
end;

procedure TDragLintCallViewDockable.CustomizeToolBar(AToolBar: TToolBar);  // dl:ok empty-procedure-body@c144 -- REVIEWED 2026-12-25 INTACustomDockableForm member this window does not use
begin
end;

procedure TDragLintCallViewDockable.SaveWindowState(ADesktop: TCustomIniFile; const ASection: string; AIsProject: Boolean);  // dl:ok empty-procedure-body@79e3 -- REVIEWED 2026-12-25 INTACustomDockableForm member this window does not use
begin
end;

procedure TDragLintCallViewDockable.LoadWindowState(ADesktop: TCustomIniFile; const ASection: string);  // dl:ok empty-procedure-body@ac84 -- REVIEWED 2026-12-25 INTACustomDockableForm member this window does not use
begin
end;

function TDragLintCallViewDockable.GetEditState: TEditState;
begin
  Result:= [];
end;

function TDragLintCallViewDockable.EditAction(AAction: TEditAction): Boolean;
begin
  Result:= False;
end;

{ ---- public ---- }

procedure EnsureRegistered;
begin
  var Services: INTAServices;
  if GRegistered or not Supports(BorlandIDEServices, INTAServices, Services) then
    Exit;
  if not Assigned(GWatch) then
    GWatch:= TCallViewFormWatch.Create(nil);
  if not Assigned(GDockable) then
    GDockable:= TDragLintCallViewDockable.Create;
  Services.RegisterDockableForm(GDockable);
  GRegistered:= True;
end;

procedure RegisterDragLintCallView(const pClient: TCallViewClientFunc);
begin
  GClient:= pClient;
  EnsureRegistered;
end;

procedure ShowDragLintCallView;
begin
  var Services: INTAServices;
  if not Supports(BorlandIDEServices, INTAServices, Services) then
    Exit;
  EnsureRegistered;
  if not Assigned(GForm) then
  begin
    GForm:= Services.CreateDockableForm(GDockable);
    if Assigned(GForm) then
      GForm.FreeNotification(GWatch);
  end;
  if not Assigned(GForm) then
    Exit;
  if GForm.WindowState = wsMinimized then
    GForm.WindowState:= wsNormal;
  GForm.Show;
end;

procedure UnregisterDragLintCallView;
begin
  if Assigned(GFrame) then
  begin
    GFrame.EndView; { its timer and its questions end here, not when the IDE frees the window }
  end;
  var Services: INTAServices;
  if GRegistered and Supports(BorlandIDEServices, INTAServices, Services) then
    try
      Services.UnregisterDockableForm(GDockable);
    except
      { the IDE is tearing down; nothing left to unregister from }
    end;
  GRegistered:= False;
  GForm:= nil;  { owned and freed by the IDE }
  GDockable:= nil;
  GClient:= nil;
  FreeAndNil(GWatch);
end;

initialization

finalization
  UnregisterDragLintCallView;

end.
