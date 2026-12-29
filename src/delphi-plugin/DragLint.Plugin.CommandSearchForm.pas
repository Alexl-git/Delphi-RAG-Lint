unit DragLint.Plugin.CommandSearchForm;

/// <summary>Command search popup (2.1, N49 slice 3): one edit, one tree, live filter over the shared catalogue.</summary>
/// <remarks>VCL only, NO ToolsAPI, so a DLTester test builds it in a plain host. The matcher and the catalogue are
/// DragLint.Plugin.CommandSearch. UI thread only.</remarks>

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Menus,
  Vcl.StdCtrls,
  Vcl.ComCtrls,
  DragLint.Plugin.CommandSearch;

type
  /// <summary>Raised when the owner picks a command row (Enter or double click).</summary>
  TDLCommandRunEvent = procedure(const pCommand: TDLCatalogCommand) of object;

  /// <summary>The popup: type to filter, Up/Down move, Right/Left open and close a group, Enter runs, Esc clears then
  /// closes.</summary>
  /// <remarks>Tree rows: a group node (Data = 0) with its rows below it, collapsed when it holds more than
  /// GROUP_OPEN_MAX rows; then every hit flat. A command row carries its catalogue index + 1 in Data.</remarks>
  TDLCommandSearchForm = class(TForm)
  strict private
    FCommands: TArray<TDLCatalogCommand>;
    FEdit: TEdit;
    FTree: TTreeView;
    FOnRun: TDLCommandRunEvent;
    procedure EditChange(pSender: TObject);
    procedure TreeDblClick(pSender: TObject);
    procedure FormKey(pSender: TObject; var pKey: Word; pShift: TShiftState);
    procedure AddCommandNode(pParent: TTreeNode; pIndex: Integer);
  public
    /// <summary>Builds the popup over a catalogue.</summary>
    /// <param name="pOwner">VCL owner; may be nil.</param>
    /// <param name="pCommands">The catalogue (LoadCatalog); copied.</param>
    /// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
    constructor CreateSearch(pOwner: TComponent; const pCommands: TArray<TDLCatalogCommand>; pPPI: Integer = 0);
    /// <summary>Fills the tree for a pattern; an empty pattern empties it.</summary>
    /// <param name="pText">The typed pattern (SearchCommands rules).</param>
    procedure ApplyFilter(const pText: string);
    /// <summary>The key rules of the popup; the form's own KeyDown calls it.</summary>
    /// <param name="pKey">Virtual key; set to 0 when handled.</param>
    procedure ProcessKey(var pKey: Word);
    /// <summary>Fires OnRun for the selected command row; a group row toggles open or closed.</summary>
    /// <returns>True when OnRun fired.</returns>
    function RunSelected: Boolean;
    /// <summary>The filter box.</summary>
    property Edit: TEdit read FEdit;
    /// <summary>The result tree.</summary>
    property Tree: TTreeView read FTree;
    /// <summary>Called with the picked row; the popup closes (ModalResult mrOk) right after.</summary>
    property OnRun: TDLCommandRunEvent read FOnRun write FOnRun;
  end;

const
  /// <summary>A group with more rows than this starts collapsed.</summary>
  GROUP_OPEN_MAX = 3;

/// <summary>Shows the popup modally; after it closes with a pick, pOnRun is called with the row (so a menu item that
/// opens its own dialog never runs inside this one).</summary>
/// <param name="pCommands">The catalogue.</param>
/// <param name="pOnRun">Called once after the popup closed, only when a row was picked.</param>
procedure ShowCommandSearch(const pCommands: TArray<TDLCatalogCommand>; const pOnRun: TDLCommandRunEvent);

/// <summary>Clicks the menu item named by a catalogue path ('drag-lint &gt; Refactor &gt; Rename Symbol...').</summary>
/// <param name="pRoot">Parent whose Items hold the first path level (the main menu's Items).</param>
/// <param name="pPath">Levels separated by ' &gt; '; '&amp;' and case are ignored; a trailing '...' may be missing.</param>
/// <returns>True when the item was found, enabled and clicked; False = "not in this build".</returns>
function RunMenuPath(pRoot: TMenuItem; const pPath: string): Boolean;

implementation

uses
  DragLint.Plugin.HintText,
  Winapi.Windows,
  System.Types,
  System.StrUtils,
  DragLint.Plugin.ThemeHook,
  DragLint.Plugin.TreeSelection;

const
  PATH_SEP = ' > ';
  FORM_WIDTH = 560;
  FORM_HEIGHT = 420;
  EDIT_MARGIN = 6;
  EDIT_HEIGHT = 24;
  ELLIPSIS = '...';

type
  /// <summary>Carries the pick out of the modal loop.</summary>
  TPickHolder = class
  public
    Picked: Boolean;
    Command: TDLCatalogCommand;
    procedure Take(const pCommand: TDLCatalogCommand);
  end;

procedure TPickHolder.Take(const pCommand: TDLCatalogCommand);
begin
  Command:= pCommand;
  Picked:= True;
end;

function PlainCaption(const pText: string): string;
begin
  Result:= Trim(StringReplace(pText, '&', '', [rfReplaceAll]));
end;

function CaptionMatches(const pItemCaption, pSegment: string): Boolean;
var
  LItem, LSeg: string;
begin
  LItem:= PlainCaption(pItemCaption);
  LSeg:= PlainCaption(pSegment);
  Result:= SameText(LItem, LSeg)
    or SameText(ReplaceStr(LItem, ELLIPSIS, ''), ReplaceStr(LSeg, ELLIPSIS, ''));
end;

function RunMenuPath(pRoot: TMenuItem; const pPath: string): Boolean;
var
  LParts: TArray<string>;
  LPart: string;
  LCur: TMenuItem;
  LNext: TMenuItem;
  LChild: TMenuItem;
begin
  Result:= False;
  if (pRoot = nil) or (pPath = '') then Exit;
  LParts:= SplitString(StringReplace(pPath, PATH_SEP, #1, [rfReplaceAll]), #1);
  LCur:= pRoot;
  for LPart in LParts do
  begin
    LNext:= nil;
    for LChild in LCur do
      if CaptionMatches(LChild.Caption, LPart) then
      begin
        LNext:= LChild;
        Break;
      end;
    if LNext = nil then Exit;
    LCur:= LNext;
  end;
  if (LCur = pRoot) or (not LCur.Enabled) or (LCur.Count > 0) then Exit;
  LCur.Click;
  Result:= True;
end;

constructor TDLCommandSearchForm.CreateSearch(pOwner: TComponent; const pCommands: TArray<TDLCatalogCommand>; pPPI: Integer);
var
  LMargin: Integer;
  LTreeTop: Integer;
begin
  inherited CreateScaledNew(pOwner, pPPI);
  ThemeUiFont(Font, CurrentPPI);
  LMargin:= ScaleValue(EDIT_MARGIN);
  FCommands:= Copy(pCommands);
  Caption:= 'Find Command';
  BorderStyle:= bsSizeable;
  Position:= poScreenCenter;
  ClientWidth:= ScaleValue(FORM_WIDTH);
  ClientHeight:= ScaleValue(FORM_HEIGHT);
  KeyPreview:= True;
  OnKeyDown:= FormKey;
  FEdit:= TEdit.Create(Self);
  FEdit.Parent:= Self;
  FEdit.SetBounds(LMargin, LMargin, ClientWidth - 2 * LMargin, ScaleValue(EDIT_HEIGHT));
  FEdit.Anchors:= [akLeft, akTop, akRight];
  SetReadableHint(FEdit, 'Type a command: name, initials (rs), or *re*sy*');
  FEdit.OnChange:= EditChange;
  FTree:= TTreeView.Create(Self);
  FTree.Parent:= Self;
  LTreeTop:= FEdit.Top + FEdit.Height + LMargin; { the edit follows the height of its font }
  FTree.SetBounds(LMargin, LTreeTop, ClientWidth - 2 * LMargin, ClientHeight - LTreeTop - LMargin);
  FTree.Anchors:= [akLeft, akTop, akRight, akBottom];
  FTree.ReadOnly:= True;
  FTree.HideSelection:= False;
  ShowSelectionInThemeColors(FTree);
  FTree.OnDblClick:= TreeDblClick;
  ActiveControl:= FEdit;
  ThemeForm(Self, TDLCommandSearchForm);
end;

procedure TDLCommandSearchForm.AddCommandNode(pParent: TTreeNode; pIndex: Integer);
var
  LNode: TTreeNode;
  LText: string;
begin
  if (pIndex < 0) or (pIndex >= Length(FCommands)) then Exit;
  LText:= FCommands[pIndex].Caption;
  if FCommands[pIndex].Kind = ckMenu then
    LText:= LText + '   [menu: ' + FCommands[pIndex].Path + ']'
  else if FCommands[pIndex].About <> '' then
    LText:= LText + '   ' + FCommands[pIndex].About;
  LNode:= FTree.Items.AddChild(pParent, LText);
  LNode.Data:= Pointer(pIndex + 1);
end;

procedure TDLCommandSearchForm.ApplyFilter(const pText: string);
var
  LRes: TDLSearchResult;
  LGroup: TDLGroupHit;
  LHit: TDLCommandHit;
  LNode: TTreeNode;
  LIdx: Integer;
begin
  FTree.Items.BeginUpdate;
  try
    FTree.Items.Clear;
    if Trim(pText) = '' then Exit;
    LRes:= SearchCommands(FCommands, pText);
    for LGroup in LRes.Groups do
    begin
      LNode:= FTree.Items.Add(nil, LGroup.Name + ' (' + IntToStr(Length(LGroup.Items)) + ')');
      LNode.Data:= nil;
      for LIdx in LGroup.Items do
        AddCommandNode(LNode, LIdx);
      LNode.Expanded:= Length(LGroup.Items) <= GROUP_OPEN_MAX;
    end;
    for LHit in LRes.Hits do
      AddCommandNode(nil, LHit.Index);
    if FTree.Items.Count > 0 then
      FTree.Items[0].Selected:= True;
  finally
    FTree.Items.EndUpdate;
  end;
end;

procedure TDLCommandSearchForm.EditChange(pSender: TObject);
begin
  ApplyFilter(FEdit.Text);
end;

function TDLCommandSearchForm.RunSelected: Boolean;
var
  LNode: TTreeNode;
begin
  Result:= False;
  LNode:= FTree.Selected;
  if LNode = nil then Exit;
  if LNode.Data = nil then
  begin
    LNode.Expanded:= not LNode.Expanded;
    Exit;
  end;
  if Assigned(FOnRun) then
  begin
    FOnRun(FCommands[Integer(LNode.Data) - 1]);
    Result:= True;
  end;
  ModalResult:= mrOk;
end;

procedure TDLCommandSearchForm.TreeDblClick(pSender: TObject);
begin
  RunSelected;
end;

procedure TDLCommandSearchForm.ProcessKey(var pKey: Word);
var
  LNode: TTreeNode;
begin
  LNode:= FTree.Selected;
  case pKey of
    VK_DOWN:
      begin
        LNode:= if LNode = nil then FTree.Items.GetFirstNode else LNode.GetNextVisible;
        if LNode <> nil then LNode.Selected:= True;
        pKey:= 0;
      end;
    VK_UP:
      begin
        if LNode <> nil then LNode:= LNode.GetPrevVisible;
        if LNode <> nil then LNode.Selected:= True;
        pKey:= 0;
      end;
    VK_RIGHT:
      if (LNode <> nil) and (LNode.Data = nil) and (FEdit.SelStart >= Length(FEdit.Text)) then
      begin
        LNode.Expanded:= True;
        pKey:= 0;
      end;
    VK_LEFT:
      if (LNode <> nil) and (FEdit.SelStart = 0) then
      begin
        if LNode.Data <> nil then LNode:= LNode.Parent;
        if LNode <> nil then
        begin
          LNode.Expanded:= False;
          LNode.Selected:= True;
          pKey:= 0;
        end;
      end;
    VK_RETURN:
      begin
        RunSelected;
        pKey:= 0;
      end;
    VK_ESCAPE:
      begin
        if FEdit.Text <> '' then FEdit.Clear
        else ModalResult:= mrCancel;
        pKey:= 0;
      end;
  end;
end;

procedure TDLCommandSearchForm.FormKey(pSender: TObject; var pKey: Word; pShift: TShiftState);
begin
  ProcessKey(pKey);
end;

procedure ShowCommandSearch(const pCommands: TArray<TDLCatalogCommand>; const pOnRun: TDLCommandRunEvent);
var
  LForm: TDLCommandSearchForm;
  LHolder: TPickHolder;
begin
  LHolder:= TPickHolder.Create;
  try
    LForm:= TDLCommandSearchForm.CreateSearch(nil, pCommands);
    try
      LForm.OnRun:= LHolder.Take;
      LForm.ShowModal;
    finally
      LForm.Free;
    end;
    if LHolder.Picked and Assigned(pOnRun) then
      pOnRun(LHolder.Command);
  finally
    LHolder.Free;
  end;
end;

end.
