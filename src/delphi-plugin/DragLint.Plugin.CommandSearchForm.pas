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
    constructor CreateSearch(pOwner: TComponent; const pCommands: TArray<TDLCatalogCommand>);
    /// <summary>Fills the tree for a pattern; an empty pattern empties it.</summary>
    /// <param name="pText">The typed pattern (SearchCommands rules).</param>
    procedure ApplyFilter(const pText: string);
    /// <summary>The key rules of the popup; the form's own KeyDown calls it.</summary>
    /// <param name="pKey">Virtual key; set to 0 when handled.</param>
    /// <param name="pShift">Modifier state.</param>
    procedure ProcessKey(var pKey: Word; pShift: TShiftState);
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
  Winapi.Windows,
  System.Types,
  System.StrUtils;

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
  lItem, lSeg: string;
begin
  lItem:= PlainCaption(pItemCaption);
  lSeg:= PlainCaption(pSegment);
  Result:= SameText(lItem, lSeg)
    or SameText(ReplaceStr(lItem, ELLIPSIS, ''), ReplaceStr(lSeg, ELLIPSIS, ''));
end;

function RunMenuPath(pRoot: TMenuItem; const pPath: string): Boolean;
var
  lParts: TArray<string>;
  lCur: TMenuItem;
  lNext: TMenuItem;
  lI, lJ: Integer;
begin
  Result:= False;
  if (pRoot = nil) or (pPath = '') then Exit;
  lParts:= SplitString(StringReplace(pPath, PATH_SEP, #1, [rfReplaceAll]), #1);
  lCur:= pRoot;
  for lI:= 0 to High(lParts) do
  begin
    lNext:= nil;
    for lJ:= 0 to lCur.Count - 1 do
      if CaptionMatches(lCur.Items[lJ].Caption, lParts[lI]) then
      begin
        lNext:= lCur.Items[lJ];
        Break;
      end;
    if lNext = nil then Exit;
    lCur:= lNext;
  end;
  if (lCur = pRoot) or (not lCur.Enabled) or (lCur.Count > 0) then Exit;
  lCur.Click;
  Result:= True;
end;

constructor TDLCommandSearchForm.CreateSearch(pOwner: TComponent; const pCommands: TArray<TDLCatalogCommand>);
begin
  inherited CreateNew(pOwner);
  FCommands:= Copy(pCommands);
  Caption:= 'Find Command';
  BorderStyle:= bsSizeable;
  Position:= poScreenCenter;
  ClientWidth:= FORM_WIDTH;
  ClientHeight:= FORM_HEIGHT;
  KeyPreview:= True;
  OnKeyDown:= FormKey;
  FEdit:= TEdit.Create(Self);
  FEdit.Parent:= Self;
  FEdit.SetBounds(EDIT_MARGIN, EDIT_MARGIN, ClientWidth - 2 * EDIT_MARGIN, EDIT_HEIGHT);
  FEdit.Anchors:= [akLeft, akTop, akRight];
  FEdit.TextHint:= 'Type a command: name, initials (rs), or *re*sy*';
  FEdit.OnChange:= EditChange;
  FTree:= TTreeView.Create(Self);
  FTree.Parent:= Self;
  FTree.SetBounds(EDIT_MARGIN, EDIT_HEIGHT + 2 * EDIT_MARGIN, ClientWidth - 2 * EDIT_MARGIN,
    ClientHeight - EDIT_HEIGHT - 3 * EDIT_MARGIN);
  FTree.Anchors:= [akLeft, akTop, akRight, akBottom];
  FTree.ReadOnly:= True;
  FTree.HideSelection:= False;
  FTree.OnDblClick:= TreeDblClick;
  ActiveControl:= FEdit;
end;

procedure TDLCommandSearchForm.AddCommandNode(pParent: TTreeNode; pIndex: Integer);
var
  lNode: TTreeNode;
  lText: string;
begin
  lText:= FCommands[pIndex].Caption;
  if FCommands[pIndex].Kind = ckMenu then
    lText:= lText + '   [menu: ' + FCommands[pIndex].Path + ']'
  else if FCommands[pIndex].About <> '' then
    lText:= lText + '   ' + FCommands[pIndex].About;
  lNode:= FTree.Items.AddChild(pParent, lText);
  lNode.Data:= Pointer(pIndex + 1);
end;

procedure TDLCommandSearchForm.ApplyFilter(const pText: string);
var
  lRes: TDLSearchResult;
  lGroup: TDLGroupHit;
  lHit: TDLCommandHit;
  lNode: TTreeNode;
  lIdx: Integer;
begin
  FTree.Items.BeginUpdate;
  try
    FTree.Items.Clear;
    if Trim(pText) = '' then Exit;
    lRes:= SearchCommands(FCommands, pText);
    for lGroup in lRes.Groups do
    begin
      lNode:= FTree.Items.Add(nil, lGroup.Name + ' (' + IntToStr(Length(lGroup.Items)) + ')');
      lNode.Data:= nil;
      for lIdx in lGroup.Items do
        AddCommandNode(lNode, lIdx);
      lNode.Expanded:= Length(lGroup.Items) <= GROUP_OPEN_MAX;
    end;
    for lHit in lRes.Hits do
      AddCommandNode(nil, lHit.Index);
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
  lNode: TTreeNode;
begin
  Result:= False;
  lNode:= FTree.Selected;
  if lNode = nil then Exit;
  if lNode.Data = nil then
  begin
    lNode.Expanded:= not lNode.Expanded;
    Exit;
  end;
  if Assigned(FOnRun) then
  begin
    FOnRun(FCommands[Integer(lNode.Data) - 1]);
    Result:= True;
  end;
  ModalResult:= mrOk;
end;

procedure TDLCommandSearchForm.TreeDblClick(pSender: TObject);
begin
  RunSelected;
end;

procedure TDLCommandSearchForm.ProcessKey(var pKey: Word; pShift: TShiftState);
var
  lNode: TTreeNode;
begin
  lNode:= FTree.Selected;
  case pKey of
    VK_DOWN:
      begin
        if lNode = nil then lNode:= FTree.Items.GetFirstNode
        else lNode:= lNode.GetNextVisible;
        if lNode <> nil then lNode.Selected:= True;
        pKey:= 0;
      end;
    VK_UP:
      begin
        if lNode <> nil then lNode:= lNode.GetPrevVisible;
        if lNode <> nil then lNode.Selected:= True;
        pKey:= 0;
      end;
    VK_RIGHT:
      if (lNode <> nil) and (lNode.Data = nil) and (FEdit.SelStart >= Length(FEdit.Text)) then
      begin
        lNode.Expanded:= True;
        pKey:= 0;
      end;
    VK_LEFT:
      if (lNode <> nil) and (FEdit.SelStart = 0) then
      begin
        if lNode.Data <> nil then lNode:= lNode.Parent;
        if lNode <> nil then
        begin
          lNode.Expanded:= False;
          lNode.Selected:= True;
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
  ProcessKey(pKey, pShift);
end;

procedure ShowCommandSearch(const pCommands: TArray<TDLCatalogCommand>; const pOnRun: TDLCommandRunEvent);
var
  lForm: TDLCommandSearchForm;
  lHolder: TPickHolder;
begin
  lHolder:= TPickHolder.Create;
  try
    lForm:= TDLCommandSearchForm.CreateSearch(nil, pCommands);
    try
      lForm.OnRun:= lHolder.Take;
      lForm.ShowModal;
    finally
      lForm.Free;
    end;
    if lHolder.Picked and Assigned(pOnRun) then
      pOnRun(lHolder.Command);
  finally
    lHolder.Free;
  end;
end;

end.
