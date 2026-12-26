unit DragLint.Plugin.Dialogs;

{ IDEFIX27 (2.7): the windows of small plugin dialogs, built in code at the resolution of the screen. ToolsAPI-free like
  DragLint.Plugin.ThemeHook, so the layout tests can build them at 96, 144 and 192 dpi; the units that show them (Editor, AboutForm,
  LintOptionsFrame, SymbolSearchForm, AiDescribeIde, Cmd.ExtractInterface) use ToolsAPI and keep the behaviour. }

interface

uses
  System.Classes
  , Vcl.Controls
  , Vcl.Forms
  , Vcl.StdCtrls
  , Vcl.ComCtrls
  ;

type
  /// <summary>The Symbol Search window and the controls its handler works with.</summary>
  /// <remarks>A value record; Form owns the other three.</remarks>
  TSymbolSearchWindow = record
    /// <summary>The window; the caller frees it.</summary>
    Form: TForm;
    /// <summary>Where the name is typed.</summary>
    Edit: TEdit;
    /// <summary>The found symbols.</summary>
    List: TListView;
    /// <summary>The line under the list.</summary>
    Status: TLabel;
  end;

/// <summary>Asks the user to pick one line of a list.</summary>
/// <param name="pCaption">Window caption.</param>
/// <param name="pPrompt">The text above the list.</param>
/// <param name="pItems">The lines; the first is selected.</param>
/// <returns>The 0-based index of the line, or -1 on Cancel.</returns>
/// <remarks>Themed, modal; a double click on a line answers like OK. Main thread only.</remarks>
function IdePickFromList(const pCaption, pPrompt: string; const pItems: array of string): Integer;

/// <summary>Builds the window of IdePickFromList, themed, without showing it.</summary>
/// <param name="pCaption">Window caption.</param>
/// <param name="pPrompt">The text above the list; wraps.</param>
/// <param name="pItems">The lines; the first is selected.</param>
/// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
/// <returns>The dialog; until it is shown its ActiveControl is the TListBox. The caller frees it.</returns>
function BuildPickListDialog(const pCaption, pPrompt: string; const pItems: array of string; pPPI: Integer = 0): TForm;  // dl:ok unused-public-symbol@2a5e -- REVIEWED 2026-12-24 IDEFIX27: public for the layout tests (area v270idefix27)

/// <summary>Builds a dialog with a text, a list of check boxes, OK and Cancel, themed, without showing it.</summary>
/// <param name="pCaption">Window caption; short, the window is narrow.</param>
/// <param name="pPrompt">The text above the list; wraps.</param>
/// <param name="pItems">The lines, none ticked.</param>
/// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
/// <returns>The dialog; until it is shown its ActiveControl is the TCheckListBox. The caller frees it.</returns>
function BuildCheckListDialog(const pCaption, pPrompt: string; const pItems: array of string; pPPI: Integer = 0): TForm;

/// <summary>Builds a read-only text window with Copy to clipboard and Close, themed, without showing it.</summary>
/// <param name="pCaption">Window caption.</param>
/// <param name="pText">The text, shown in the code font of the IDE.</param>
/// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
/// <returns>The dialog, resizable. The caller frees it.</returns>
function BuildTextDialog(const pCaption, pText: string; pPPI: Integer = 0): TForm;

/// <summary>Builds a window with a list, one action button and Close, not themed yet.</summary>
/// <param name="pOwner">The owner of the window.</param>
/// <param name="pCaption">Window caption.</param>
/// <param name="pAction">Caption of the action button.</param>
/// <param name="pList">The empty list.</param>
/// <param name="pButton">The action button; the caller sets OnClick.</param>
/// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
/// <returns>The dialog, resizable. The caller fills the list, themes the window and frees it.</returns>
function BuildListActionDialog(pOwner: TComponent; const pCaption, pAction: string; out pList: TListBox; out pButton: TButton;
  pPPI: Integer = 0): TForm;

/// <summary>Builds the Symbol Search window without its search-mode box.</summary>
/// <param name="pPPI">Pixels per inch to lay out for; 0 = the screen's.</param>
/// <returns>The window and its controls. The caller frees Form.</returns>
/// <remarks>It has the IDE font but no IDE theme: the theme engine raised an access violation while the search timer repainted the
/// window (v0.49), so it is kept out of VCL styles.</remarks>
function BuildSymbolSearchWindow(pPPI: Integer = 0): TSymbolSearchWindow;

/// <summary>Gives the Symbol Search result list its four columns.</summary>
/// <param name="pList">The list, already on its parent: the widths follow its resolution.</param>
procedure AddSymbolColumns(pList: TListView);

/// <summary>Puts a selector on the right end of an edit's line: the edit gets narrower, the box takes the room.</summary>
/// <param name="pEdit">The edit, at its full width.</param>
/// <param name="pBox">The selector, already on the same parent.</param>
procedure PlaceBesideEdit(pEdit: TEdit; pBox: TControl);

implementation

uses
  System.SysUtils
  , System.Math
  , System.UITypes
  , Vcl.CheckLst
  , Vcl.Clipbrd
  , Vcl.Graphics
  , DragLint.Plugin.ThemeHook
  ;

const
  { pixels at 96 dpi }
  DLG_GAP        = 8;
  BUTTON_HEIGHT  = 25;
  BUTTON_WIDTH   = 90;
  COPY_WIDTH     = 150;
  PICK_WIDTH     = 640;
  PICK_HEIGHT    = 320;
  CHECK_WIDTH    = 360;
  CHECK_HEIGHT   = 360;
  TEXT_WIDTH     = 984;
  TEXT_HEIGHT    = 620;
  ACTION_WIDTH   = 560;
  ACTION_HEIGHT  = 280;
  SEARCH_WIDTH   = 604;
  SEARCH_HEIGHT  = 441;
  STATUS_HEIGHT  = 20;
  MODE_BOX_WIDTH = 130;
  MODE_BOX_GAP   = 4;
  { points }
  FALLBACK_CODE_SIZE = 9;

type
  TListClass = class of TCustomListBox;

  { The Copy button of BuildTextDialog; the window owns it. }
  TTextCopier = class(TComponent)
  strict private
    FText: string;
  public
    constructor CreateFor(pOwner: TComponent; const pText: string);
    procedure CopyText(Sender: TObject);
  end;

  { A double click on a line answers like OK; the window owns it. }
  TListAccept = class(TComponent)
  public
    procedure Accept(Sender: TObject);
  end;

constructor TTextCopier.CreateFor(pOwner: TComponent; const pText: string);
begin
  inherited Create(pOwner);
  FText:= pText;
end;

procedure TTextCopier.CopyText(Sender: TObject);
begin
  Clipboard.AsText:= FText;
end;

procedure TListAccept.Accept(Sender: TObject);
begin
  if (Sender as TListBox).ItemIndex >= 0 then (Owner as TForm).ModalResult:= mrOk;
end;

{ A button on the bottom line, its right edge at pRight; pRight moves to its left, one gap further. }
function AddBottomButton(pDlg: TForm; const pCaption: string; pResult: TModalResult; pWidth: Integer; var pRight: Integer): TButton;
begin
  Result:= TButton.Create(pDlg);
  Result.Parent:= pDlg;
  Result.Caption:= pCaption;
  Result.ModalResult:= pResult;
  Result.SetBounds(pRight - pDlg.ScaleValue(pWidth), pDlg.ClientHeight - pDlg.ScaleValue(DLG_GAP + BUTTON_HEIGHT),
    pDlg.ScaleValue(pWidth), pDlg.ScaleValue(BUTTON_HEIGHT));
  Result.Anchors:= [akRight, akBottom];
  pRight:= Result.Left - pDlg.ScaleValue(DLG_GAP);
end;

{ pControl from pTop down to the bottom button line, over the full width. }
procedure FillAboveButtons(pDlg: TForm; pControl: TControl; pTop: Integer);
begin
  var Margin: Integer:= pDlg.ScaleValue(DLG_GAP);
  pControl.SetBounds(Margin, pTop, pDlg.ClientWidth - (2 * Margin),
    pDlg.ClientHeight - pDlg.ScaleValue(BUTTON_HEIGHT) - (2 * Margin) - pTop);
  pControl.Anchors:= [akLeft, akTop, akRight, akBottom];
end;

{ A text, a list of the given class with pItems, OK and Cancel; themed, the list is the ActiveControl. }
function BuildListDialog(pListClass: TListClass; const pCaption, pPrompt: string; const pItems: array of string;
  pWidth, pHeight, pPPI: Integer): TForm;
var
  Dlg   : TForm;
  Prompt: TLabel;
  List  : TCustomListBox;
begin
  Dlg:= NewScaledDialog(nil, pCaption, bsDialog, pWidth, pHeight, pPPI);
  try
    var Margin: Integer:= Dlg.ScaleValue(DLG_GAP);
    var Right: Integer:= Dlg.ClientWidth - Margin;
    AddBottomButton(Dlg, 'Cancel', mrCancel, BUTTON_WIDTH, Right).Cancel:= True;
    AddBottomButton(Dlg, 'OK', mrOk, BUTTON_WIDTH, Right).Default:= True;
    Prompt:= TLabel.Create(Dlg);
    Prompt.Parent:= Dlg;
    Prompt.Caption:= pPrompt;
    Prompt.SetBounds(Margin, Margin, Dlg.ClientWidth - (2 * Margin), Prompt.Height);
    Prompt.WordWrap:= True;
    List:= pListClass.Create(Dlg);  // dl:ok maybe-object-leak@2b35 -- REVIEWED 2026-12-25 IDEFIX27: owned by the dialog, which the caller frees
    List.Parent:= Dlg;
    FillAboveButtons(Dlg, List, Prompt.Top + Prompt.Height + Margin);
    for var Item: string in pItems do List.Items.Add(Item);
    if List.Items.Count > 0 then List.ItemIndex:= 0;
    Dlg.ActiveControl:= List;
    ThemeForm(Dlg, TForm);
  except
    Dlg.Free;
    raise;
  end;
  Result:= Dlg;
end;

function BuildPickListDialog(const pCaption, pPrompt: string; const pItems: array of string; pPPI: Integer): TForm;
begin
  Result:= BuildListDialog(TListBox, pCaption, pPrompt, pItems, PICK_WIDTH, PICK_HEIGHT, pPPI);
  (Result.ActiveControl as TListBox).OnDblClick:= TListAccept.Create(Result).Accept;
end;

function BuildCheckListDialog(const pCaption, pPrompt: string; const pItems: array of string; pPPI: Integer): TForm;
begin
  Result:= BuildListDialog(TCheckListBox, pCaption, pPrompt, pItems, CHECK_WIDTH, CHECK_HEIGHT, pPPI);
end;

function IdePickFromList(const pCaption, pPrompt: string; const pItems: array of string): Integer;
var
  Dlg: TForm;
begin
  Dlg:= BuildPickListDialog(pCaption, pPrompt, pItems);
  try
    { read now: a click on OK makes the button the active control }
    var List: TListBox:= Dlg.ActiveControl as TListBox;
    Result:= if Dlg.ShowModal = mrOk then List.ItemIndex else -1;
  finally
    Dlg.Free;
  end;
end;

function BuildTextDialog(const pCaption, pText: string; pPPI: Integer): TForm;
var
  Dlg : TForm;
  Memo: TMemo;
begin
  Dlg:= NewScaledDialog(nil, pCaption, bsSizeable, TEXT_WIDTH, TEXT_HEIGHT, pPPI);
  try
    if pPPI = 0 then Dlg.Height:= Min(Dlg.Height, Screen.WorkAreaHeight);
    var Margin: Integer:= Dlg.ScaleValue(DLG_GAP);
    var Right: Integer:= Dlg.ClientWidth - Margin;
    var CloseBtn: TButton:= AddBottomButton(Dlg, 'Close', mrOk, BUTTON_WIDTH, Right);
    CloseBtn.Cancel:= True;
    CloseBtn.Default:= True;
    AddBottomButton(Dlg, 'Copy to clipboard', mrNone, COPY_WIDTH, Right).OnClick:= TTextCopier.CreateFor(Dlg, pText).CopyText;
    Memo:= TMemo.Create(Dlg);
    Memo.Parent:= Dlg;
    FillAboveButtons(Dlg, Memo, Margin);
    Memo.ScrollBars:= ssBoth;
    Memo.WordWrap:= False;
    Memo.ReadOnly:= True;
    Dlg.ActiveControl:= CloseBtn;
    ThemeForm(Dlg, TForm);
    if not ThemeCodeFont(Memo.Font, if pPPI > 0 then pPPI else Dlg.CurrentPPI) then { fixed-width text: the IDE editor font }
    begin
      Memo.Font.Name:= 'Consolas';  // theme-ok: fallback outside the IDE or with no editor font
      Memo.Font.Size:= FALLBACK_CODE_SIZE;
    end;
    Memo.Color:= ThemeColor(clWindow);
    Memo.Font.Color:= ThemeColor(clWindowText);
    Memo.Text:= pText;
  except
    Dlg.Free;
    raise;
  end;
  Result:= Dlg;
end;

function BuildListActionDialog(pOwner: TComponent; const pCaption, pAction: string; out pList: TListBox; out pButton: TButton;
  pPPI: Integer): TForm;
var
  Dlg: TForm;
begin
  Dlg:= NewScaledDialog(pOwner, pCaption, bsSizeable, ACTION_WIDTH, ACTION_HEIGHT, pPPI); // theme-ok: the caller fills the list, then themes the window
  try
    var Right: Integer:= Dlg.ClientWidth - Dlg.ScaleValue(DLG_GAP);
    AddBottomButton(Dlg, 'Close', mrCancel, BUTTON_WIDTH, Right).Cancel:= True;
    pButton:= AddBottomButton(Dlg, pAction, mrNone, BUTTON_WIDTH, Right);
    pList:= TListBox.Create(Dlg);
    pList.Parent:= Dlg;
    FillAboveButtons(Dlg, pList, Dlg.ScaleValue(DLG_GAP));
  except
    Dlg.Free;
    raise;
  end;
  Result:= Dlg;
end;

procedure AddSymbolColumns(pList: TListView);
type
  TColumnSpec = record
    Title: string;
    Width: Integer;
  end;
const
  COLUMNS: array[0..3] of TColumnSpec = (
    (Title: 'Qualified Name'; Width: 240), (Title: 'Kind'; Width: 80), (Title: 'Location'; Width: 200), (Title: 'Index'; Width: 110));
begin
  for var Spec: TColumnSpec in COLUMNS do
  begin
    var Column: TListColumn:= pList.Columns.Add;
    Column.Caption:= Spec.Title;
    Column.Width:= pList.ScaleValue(Spec.Width);
  end;
end;

function BuildSymbolSearchWindow(pPPI: Integer): TSymbolSearchWindow;
var
  Dlg   : TForm;
  Edit  : TEdit;
  List  : TListView;
  Status: TLabel;
begin
  Dlg:= NewScaledDialog(nil, 'drag-lint Symbol Search', bsDialog, SEARCH_WIDTH, SEARCH_HEIGHT, pPPI); // theme-ok: kept out of the IDE theme on purpose, see the declaration
  try
    Dlg.KeyPreview:= True;
    var Margin: Integer:= Dlg.ScaleValue(DLG_GAP);
    var Inner: Integer:= Dlg.ClientWidth - (2 * Margin);

    Edit:= TEdit.Create(Dlg);
    Edit.Parent:= Dlg;
    Edit.SetBounds(Margin, Margin, Inner, Edit.Height);
    Edit.Anchors:= [akLeft, akTop, akRight];
    Edit.TextHint:= 'Type symbol name...';

    Status:= TLabel.Create(Dlg);
    Status.Parent:= Dlg;
    Status.AutoSize:= False;
    Status.SetBounds(Margin, Dlg.ClientHeight - Margin - Dlg.ScaleValue(STATUS_HEIGHT), Inner, Dlg.ScaleValue(STATUS_HEIGHT));
    Status.Anchors:= [akLeft, akBottom, akRight];
    Status.Caption:= 'Type to search...';

    List:= TListView.Create(Dlg);
    List.Parent:= Dlg;
    var Top: Integer:= Edit.Top + Edit.Height + Margin;
    List.SetBounds(Margin, Top, Inner, Status.Top - Margin - Top);
    List.Anchors:= [akLeft, akTop, akRight, akBottom];
    List.ViewStyle:= vsReport;
    List.ReadOnly:= True;
    List.FullDrag:= False;
    List.HideSelection:= False;
    List.RowSelect:= True;
    AddSymbolColumns(List);
  except
    Dlg.Free;
    raise;
  end;
  Result.Form:= Dlg;
  Result.Edit:= Edit;
  Result.List:= List;
  Result.Status:= Status;
end;

procedure PlaceBesideEdit(pEdit: TEdit; pBox: TControl);
begin
  var BoxWidth: Integer:= pEdit.ScaleValue(MODE_BOX_WIDTH);
  pEdit.Width:= pEdit.Width - BoxWidth - pEdit.ScaleValue(MODE_BOX_GAP);
  pBox.SetBounds(pEdit.Left + pEdit.Width + pEdit.ScaleValue(MODE_BOX_GAP), pEdit.Top, BoxWidth, pEdit.Height);
  pBox.Anchors:= [akTop, akRight];
end;

end.
