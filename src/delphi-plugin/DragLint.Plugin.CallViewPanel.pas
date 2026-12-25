unit DragLint.Plugin.CallViewPanel;

/// <summary>The callers view on screen: title, notice, Pin and Refresh, and the tree. The same panel fills the dockable window of
/// RAD Studio and the Calls page of DL Console.</summary>
/// <remarks>VCL only, no ToolsAPI. Shows what a TCallViewSession says; the host opens files and reports the cursor. While the panel is
/// not on screen it asks nothing. Every child has a component name for the GUI tests.</remarks>

interface

uses
  System.Classes,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Graphics,
  Vcl.Menus,
  Vcl.StdCtrls,
  DragLint.Plugin.CallView;

type
  /// <summary>Opens a place in the host's editor.</summary>
  /// <param name="pFile">Full path.</param>
  /// <param name="pLine">1-based line.</param>
  TCallViewOpen = reference to procedure(const pFile: string; pLine: Integer);

  /// <summary>The panel.</summary>
  /// <remarks>Main thread only.</remarks>
  TCallViewPanel = class(TPanel)
  strict private
    FSession: TCallViewSession;
    FHead: TPanel;
    FTitle: TStaticText;
    FNotice: TStaticText;
    FPin: TButton;
    FRefresh: TButton;
    FTree: TTreeView;
    FTimer: TTimer;
    FPressed: TTreeNode;
    FShownVersion: Integer;
    FFilling: Boolean;
    FOnOpen: TCallViewOpen;
    FOnPoll: TNotifyEvent;
    procedure BuildHead;
    procedure BuildTree;
    function AddButton(const pName, pCaption, pHint: string; pClick: TNotifyEvent): TButton;
    procedure AddMenuItem(const pCaption: string; pClick: TNotifyEvent);
    procedure SessionChanged(pNode: TCallViewNode);
    procedure ShowHead;
    procedure FitNotice;
    procedure ColourNotice;
    procedure ShowTree;
    procedure ShowBranch(pTreeNode: TTreeNode);
    function AddTreeNode(pParent: TTreeNode; pNode: TCallViewNode): TTreeNode;
    function TreeNodeOf(pNode: TCallViewNode): TTreeNode;
    procedure Act(pTreeNode: TTreeNode);
    procedure TreeMouseDown(pSender: TObject; pButton: TMouseButton; pShift: TShiftState; pX, pY: Integer);
    procedure TreeClick(pSender: TObject);
    procedure TreeKeyDown(pSender: TObject; var pKey: Word; pShift: TShiftState);
    procedure TreeExpanding(pSender: TObject; pNode: TTreeNode; var pAllow: Boolean);
    procedure PinClick(pSender: TObject);
    procedure RefreshClick(pSender: TObject);
    procedure OpenItemClick(pSender: TObject);
    procedure RootItemClick(pSender: TObject);
    procedure CopyItemClick(pSender: TObject);
    procedure TimerTick(pSender: TObject);
    function IsOnScreen: Boolean;
  protected
    /// <summary>The notice wraps, so its height follows the width.</summary>
    procedure Resize; override;
  public
    /// <summary>Builds the panel and its session.</summary>
    /// <param name="pParent">Where it sits (it also owns the panel).</param>
    /// <param name="pEngine">Answers the questions.</param>
    constructor CreateIn(pParent: TWinControl; const pEngine: ICallViewEngine);
    /// <summary>Drops the open questions.</summary>
    destructor Destroy; override;
    /// <summary>Colours of a host whose theme does not reach the controls by itself (RAD Studio).</summary>
    /// <param name="pFace">Behind the title.</param>
    /// <param name="pWindow">Behind the tree.</param>
    /// <param name="pText">All text but the notice.</param>
    procedure SetColours(pFace, pWindow, pText: TColor);
    /// <summary>What the panel shows.</summary>
    property Session: TCallViewSession read FSession;
    /// <summary>Raised when the user opens a row.</summary>
    property OnOpen: TCallViewOpen read FOnOpen write FOnOpen;
    /// <summary>Raised about every 50 ms while the panel is on screen: the host reports the cursor (Session.MoveTo).</summary>
    property OnPoll: TNotifyEvent read FOnPoll write FOnPoll;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Winapi.Windows,
  Vcl.Clipbrd,
  DragLint.Plugin.ThemeHook;

const
  TICK_MS = 50;
  HEAD_H = 32;
  GAP = 4;
  BTN_W = 76;
  PIN = 'Pin';
  UNPIN = 'Unpin';

constructor TCallViewPanel.CreateIn(pParent: TWinControl; const pEngine: ICallViewEngine);
begin
  inherited Create(pParent);
  Parent:= pParent;
  Name:= 'pnlCallView';
  Caption:= '';
  BevelOuter:= bvNone;
  Align:= alClient;
  BuildHead;
  BuildTree;
  FSession:= TCallViewSession.Create(pEngine);
  FSession.OnChange:= SessionChanged;
  ShowHead;
  FTimer:= TTimer.Create(Self);
  FTimer.Interval:= TICK_MS;
  FTimer.OnTimer:= TimerTick;
end;

destructor TCallViewPanel.Destroy;
begin
  if Assigned(FTimer) then
  begin
    FTimer.Enabled:= False;
  end;
  FreeAndNil(FSession);
  inherited;
end;

function TCallViewPanel.AddButton(const pName, pCaption, pHint: string; pClick: TNotifyEvent): TButton;
begin
  Result:= TButton.Create(Self);
  Result.Name:= pName;
  Result.Caption:= pCaption;
  Result.Hint:= pHint;
  Result.ShowHint:= True;
  Result.OnClick:= pClick;
  Result.Width:= ScaleValue(BTN_W);
  Result.AlignWithMargins:= True;
  Result.Margins.SetBounds(0, ScaleValue(GAP), ScaleValue(GAP), ScaleValue(GAP));
  Result.Parent:= FHead;
  Result.Align:= alRight;
end;

procedure TCallViewPanel.BuildHead;
begin
  FHead:= TPanel.Create(Self);
  FHead.Name:= 'pnlCallViewHead';
  FHead.Caption:= '';
  FHead.BevelOuter:= bvNone;
  FHead.Height:= ScaleValue(HEAD_H);
  FHead.Parent:= Self;
  FHead.Align:= alTop;
  FRefresh:= AddButton('btnCallViewRefresh', '&Refresh', 'Ask again, after the index was built again', RefreshClick);
  FPin:= AddButton('btnCallViewPin', PIN, 'Stay on this symbol; the view stops following the cursor', PinClick);
  FTitle:= TStaticText.Create(Self);
  FTitle.Name:= 'lblCallViewTitle';
  FTitle.AutoSize:= False;
  FTitle.ShowAccelChar:= False;
  FTitle.ShowHint:= True;
  FTitle.AlignWithMargins:= True;
  FTitle.Margins.SetBounds(ScaleValue(GAP), ScaleValue(2 * GAP), ScaleValue(GAP), 0);
  FTitle.Parent:= FHead;
  FTitle.Align:= alClient;

  FNotice:= TStaticText.Create(Self);
  FNotice.Name:= 'lblCallViewNotice';
  FNotice.AutoSize:= False;
  FNotice.ShowAccelChar:= False;
  FNotice.AlignWithMargins:= True;
  FNotice.Margins.SetBounds(ScaleValue(GAP), 0, ScaleValue(GAP), ScaleValue(GAP));
  FNotice.Top:= FHead.Height + 1;
  FNotice.Parent:= Self;
  FNotice.Align:= alTop;
end;

procedure TCallViewPanel.AddMenuItem(const pCaption: string; pClick: TNotifyEvent);
begin
  var Item:= TMenuItem.Create(Self);
  Item.Caption:= pCaption;
  Item.OnClick:= pClick;
  FTree.PopupMenu.Items.Add(Item);
end;

procedure TCallViewPanel.BuildTree;
begin
  FTree:= TTreeView.Create(Self);
  FTree.Name:= 'tvCallView';
  FTree.ReadOnly:= True;
  FTree.HideSelection:= False;
  FTree.RightClickSelect:= True;
  FTree.ToolTips:= True;
  FTree.OnMouseDown:= TreeMouseDown;
  FTree.OnClick:= TreeClick;
  FTree.OnKeyDown:= TreeKeyDown;
  FTree.OnExpanding:= TreeExpanding;
  FTree.PopupMenu:= TPopupMenu.Create(Self);
  AddMenuItem('&Open', OpenItemClick);
  AddMenuItem('&Show the callers of this one', RootItemClick);
  AddMenuItem('&Copy', CopyItemClick);
  FTree.Parent:= Self;
  FTree.Align:= alClient;
end;

procedure TCallViewPanel.SetColours(pFace, pWindow, pText: TColor);
begin
  Color:= pFace;
  FHead.Color:= pFace;
  FTitle.Font.Color:= pText;
  FTree.Color:= pWindow;
  FTree.Font.Color:= pText;
  ColourNotice;
end;

{ What is only a progress text looks like the title; the rest is a warning. }
procedure TCallViewPanel.ColourNotice;
begin
  FNotice.Font.Color:= if FSession.IsLoading then FTitle.Font.Color else ThemeStatusColor(clMaroon);
end;

procedure TCallViewPanel.Resize;
begin
  inherited;
  if Assigned(FNotice) then
  begin
    FitNotice;
  end;
end;

procedure TCallViewPanel.FitNotice;
begin
  FNotice.Visible:= FNotice.Caption <> '';
  if not FNotice.Visible or not HandleAllocated then
  begin
    Exit;
  end;
  var Area:= Rect(0, 0, ClientWidth - 2 * ScaleValue(GAP), 0);
  Canvas.Font.Assign(FNotice.Font);
  DrawText(Canvas.Handle, PChar(FNotice.Caption), -1, Area, DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX);
  if FNotice.Height <> Area.Height then
  begin
    FNotice.Height:= Area.Height;
  end;
end;

procedure TCallViewPanel.ShowHead;
begin
  FTitle.Caption:= FSession.Title;
  FTitle.Hint:= FSession.Title;
  FPin.Caption:= if FSession.Pinned then UNPIN else PIN;
  if FNotice.Caption <> FSession.Notice then
  begin
    ColourNotice;
    FNotice.Caption:= FSession.Notice;
  end;
  FitNotice;
end;

function TCallViewPanel.AddTreeNode(pParent: TTreeNode; pNode: TCallViewNode): TTreeNode;
begin
  Result:= FTree.Items.AddChildObject(pParent, pNode.Text, pNode);
  ShowBranch(Result);
end;

procedure TCallViewPanel.ShowBranch(pTreeNode: TTreeNode);
begin
  var Node:= TCallViewNode(pTreeNode.Data);
  pTreeNode.DeleteChildren;
  pTreeNode.Text:= Node.Text + (if (Node.Kind = cnRow) and (Node.Load = clLoading) then ' ...' else '');
  for var Child in Node.Children do
  begin
    AddTreeNode(pTreeNode, Child);
  end;
  if Node.Load = clClosed then
  begin
    pTreeNode.HasChildren:= True;
  end;
end;

procedure TCallViewPanel.ShowTree;
begin
  FShownVersion:= FSession.TreeVersion;
  FPressed:= nil;
  FTree.Items.BeginUpdate;
  FFilling:= True;
  try
    FTree.Items.Clear;
    for var Node in FSession.Nodes do
    begin
      var Shown:= AddTreeNode(nil, Node);
      if (Node.Kind = cnSection) and (Node.Section in [csCallers, csCallees]) then
      begin
        Shown.Expand(False);
      end;
    end;
  finally
    FFilling:= False;
    FTree.Items.EndUpdate;
  end;
  if FTree.Items.Count > 0 then
  begin
    FTree.TopItem:= FTree.Items[0];
  end;
end;

function TCallViewPanel.TreeNodeOf(pNode: TCallViewNode): TTreeNode;
begin
  Result:= FTree.Items.GetFirstNode;
  while Assigned(Result) and (Result.Data <> pNode) do
  begin
    Result:= Result.GetNext;
  end;
end;

procedure TCallViewPanel.SessionChanged(pNode: TCallViewNode);
begin
  if FShownVersion <> FSession.TreeVersion then
  begin
    ShowTree;
  end;
  if not Assigned(pNode) then
  begin
    ShowHead;
    Exit;
  end;
  var Shown:= TreeNodeOf(pNode);
  if not Assigned(Shown) then
  begin
    Exit;
  end;
  FPressed:= nil;
  FTree.Items.BeginUpdate;
  FFilling:= True;
  try
    ShowBranch(Shown);
    if (Shown.Count > 0) and not ((pNode.Kind = cnSection) and (pNode.Section = csUses)) then
    begin
      Shown.Expand(False);
    end;
  finally
    FFilling:= False;
    FTree.Items.EndUpdate;
  end;
end;

procedure TCallViewPanel.TreeExpanding(pSender: TObject; pNode: TTreeNode; var pAllow: Boolean);
begin
  if FFilling then
  begin
    Exit;
  end;
  var Node:= TCallViewNode(pNode.Data);
  if Node.Load <> clClosed then
  begin
    pAllow:= Node.Load <> clLoading;
    Exit;
  end;
  pAllow:= False; { it opens when the answer is here }
  FSession.Expand(Node);
  if Node.Load = clLoading then
  begin
    pNode.Text:= Node.Text + ' ...';
  end;
end;

{ A click opens the place; on a candidate it chooses the symbol. }
procedure TCallViewPanel.Act(pTreeNode: TTreeNode);
begin
  if not Assigned(pTreeNode) then
  begin
    Exit;
  end;
  var Node:= TCallViewNode(pTreeNode.Data);
  if Node.Kind = cnCandidate then
  begin
    FSession.ShowNode(Node)
  end
  else if Node.CanOpen and Assigned(FOnOpen) then
  begin
    FSession.NoteOpened(Node.Row.FileName, Node.Row.Line);
    FOnOpen(Node.Row.FileName, Node.Row.Line);
  end;
end;

procedure TCallViewPanel.TreeMouseDown(pSender: TObject; pButton: TMouseButton; pShift: TShiftState; pX, pY: Integer);
begin
  FPressed:= if (pButton = mbLeft) and ([htOnLabel, htOnIcon] * FTree.GetHitTestInfoAt(pX, pY) <> []) then FTree.GetNodeAt(pX, pY) else nil;
end;

procedure TCallViewPanel.TreeClick(pSender: TObject);
begin
  var Pressed:= FPressed;
  FPressed:= nil;
  Act(Pressed);
end;

procedure TCallViewPanel.TreeKeyDown(pSender: TObject; var pKey: Word; pShift: TShiftState);
begin
  if pKey <> VK_RETURN then
  begin
    Exit;
  end;
  pKey:= 0;
  Act(FTree.Selected);
end;

procedure TCallViewPanel.PinClick(pSender: TObject);
begin
  FSession.Pinned:= not FSession.Pinned;
end;

procedure TCallViewPanel.RefreshClick(pSender: TObject);
begin
  FSession.Refresh;
end;

procedure TCallViewPanel.OpenItemClick(pSender: TObject);
begin
  Act(FTree.Selected);
end;

procedure TCallViewPanel.RootItemClick(pSender: TObject);
begin
  if Assigned(FTree.Selected) then
  begin
    FSession.ShowNode(TCallViewNode(FTree.Selected.Data));
  end;
end;

procedure TCallViewPanel.CopyItemClick(pSender: TObject);
begin
  if Assigned(FTree.Selected) then
  begin
    Clipboard.AsText:= FTree.Selected.Text;
  end;
end;

{ False when another page is in front or the window is closed. A hidden parent does not change Showing of its children. }
function TCallViewPanel.IsOnScreen: Boolean;
begin
  var Control: TWinControl:= Self;
  while Assigned(Control) and Control.Showing do
  begin
    Control:= Control.Parent;
  end;
  Result:= not Assigned(Control);
end;

procedure TCallViewPanel.TimerTick(pSender: TObject);
begin
  if not IsOnScreen then
  begin
    Exit;
  end;
  if Assigned(FOnPoll) then
  begin
    FOnPoll(Self);
  end;
  FSession.Tick(GetTickCount64);
end;

end.
