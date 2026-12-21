unit DRagLint.Console.SearchBox;

/// <summary>The search box at the top of the DL Console: type a word, an abbreviation or a wildcard and see every
/// matching command, groups as a tree.</summary>
/// <remarks>A frame of its own. It holds the box and the result tree; the tree is reparented over the command list by
/// Attach and shows only while the box holds text. The matching is DragLint.Plugin.CommandSearch (shared with the IDE
/// plugin). The frame knows no form: Enter or a double click reports the chosen catalogue row through OnRun.</remarks>

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DragLint.Plugin.CommandSearch,
  DRagLint.Console.Model;

type
  /// <summary>Reports the command the user chose in the result tree.</summary>
  /// <param name="pSender">The search box.</param>
  /// <param name="pCommand">The catalogue row: a verb, or an IDE menu item (the console cannot run those).</param>
  TDLSearchRunEvent = procedure(pSender: TObject; const pCommand: TDLCatalogCommand) of object;

  /// <summary>Search edit and result tree.</summary>
  TDLSearchBox = class(TFrame)
    edtSearch: TEdit;
    trvSearchResults: TTreeView;
    /// <summary>Filters the catalogue as the user types.</summary>
    /// <param name="Sender">The box.</param>
    procedure edtSearchChange(Sender: TObject);
    /// <summary>Enter runs the first or the focused hit, Down moves into the tree, Esc clears the box.</summary>
    /// <param name="Sender">The box.</param>
    /// <param name="Key">The key; cleared when handled.</param>
    /// <param name="Shift">Modifier keys.</param>
    procedure edtSearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Enter runs the selected hit (a group opens or closes), Esc clears the box and returns to it.</summary>
    /// <param name="Sender">The tree.</param>
    /// <param name="Key">The key; cleared when handled.</param>
    /// <param name="Shift">Modifier keys.</param>
    procedure trvSearchResultsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>A double click runs the hit under it, as Enter does.</summary>
    /// <param name="Sender">The tree.</param>
    procedure trvSearchResultsDblClick(Sender: TObject);
  strict private
    FCatalog: TArray<TDLCatalogCommand>;
    FOnRun: TDLSearchRunEvent;
    procedure Fill;
    function FirstHit: TTreeNode;
    function RowAt(pIndex: Integer): TDLCatalogCommand;
    procedure RunNode(pNode: TTreeNode);
  public
    /// <summary>Puts the result tree over a host control and lets it fill that control while the box holds text.</summary>
    /// <param name="pHost">The control the results cover, normally the command list.</param>
    procedure Attach(pHost: TWinControl);
    /// <summary>Sets the commands that are searched.</summary>
    /// <param name="pCatalog">The rows of console-commands.json (verbs and IDE menu items); an empty array falls back
    /// to pForms.</param>
    /// <param name="pForms">The console's own command forms; each becomes a verb row when pCatalog is empty.</param>
    procedure SetCatalog(const pCatalog: TArray<TDLCatalogCommand>; const pForms: TArray<TDLCommandForm>);
    /// <summary>Puts the cursor in the box with its text selected (Ctrl+K, Ctrl+F).</summary>
    procedure FocusBox;
    /// <summary>Empties the box; the result tree goes away and the command list shows again.</summary>
    procedure ClearBox;
    /// <summary>Raised when the user chooses a hit.</summary>
    property OnRun: TDLSearchRunEvent read FOnRun write FOnRun;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows;

const
  GROUP_OPEN_LIMIT = 3;
  IDE_ONLY = '   [IDE only: ';

procedure TDLSearchBox.Attach(pHost: TWinControl);
begin
  trvSearchResults.Parent := pHost;
  trvSearchResults.Align := alClient;
  trvSearchResults.Visible := False;
end;

procedure TDLSearchBox.SetCatalog(const pCatalog: TArray<TDLCatalogCommand>; const pForms: TArray<TDLCommandForm>);
var
  lRow: TDLCatalogCommand;
  lForm: TDLCommandForm;
begin
  FCatalog := pCatalog;
  if FCatalog = nil then
    for lForm in pForms do
    begin
      lRow := Default(TDLCatalogCommand);
      lRow.Kind := ckVerb;
      lRow.Caption := lForm.Words;
      lRow.Path := lForm.Words;
      lRow.Group := lForm.Group;
      lRow.About := lForm.About;
      FCatalog := FCatalog + [lRow];
    end;
  Fill;
end;

procedure TDLSearchBox.FocusBox;
begin
  edtSearch.SetFocus;
  edtSearch.SelectAll;
end;

procedure TDLSearchBox.ClearBox;
begin
  edtSearch.Text := '';
end;

{ One tree leaf: the verb words, or the menu item with its path (the console cannot run an IDE menu). }
function LeafText(const pCommand: TDLCatalogCommand): string;
begin
  Result := pCommand.Caption;
  if pCommand.Kind = ckMenu then
    Result := Result + IDE_ONLY + pCommand.Path + ']';
end;

procedure TDLSearchBox.Fill;
var
  lResult: TDLSearchResult;
  lGroup: TDLGroupHit;
  lHit: TDLCommandHit;
  lNode: TTreeNode;
  lIndex: Integer;
begin
  trvSearchResults.Items.BeginUpdate;
  try
    trvSearchResults.Items.Clear;
    if Trim(edtSearch.Text) <> '' then
    begin
      lResult := SearchCommands(FCatalog, edtSearch.Text);
      for lGroup in lResult.Groups do
      begin
        lNode := trvSearchResults.Items.Add(nil, Format('%s (%d)', [lGroup.Name, Length(lGroup.Items)]));
        for lIndex in lGroup.Items do
          trvSearchResults.Items.AddChildObject(lNode, LeafText(RowAt(lIndex)), Pointer(lIndex + 1));
        if Length(lGroup.Items) <= GROUP_OPEN_LIMIT then
          lNode.Expand(False);
      end;
      for lHit in lResult.Hits do
        trvSearchResults.Items.AddObject(nil, LeafText(RowAt(lHit.Index)), Pointer(lHit.Index + 1));
    end;
  finally
    trvSearchResults.Items.EndUpdate;
  end;
  trvSearchResults.Visible := Trim(edtSearch.Text) <> '';
  if trvSearchResults.Visible then
    trvSearchResults.BringToFront;
end;

{ A catalogue row by index; an index outside it gives an empty row. }
function TDLSearchBox.RowAt(pIndex: Integer): TDLCatalogCommand;
begin
  Result := if (pIndex >= 0) and (pIndex < Length(FCatalog)) then FCatalog[pIndex] else Default(TDLCatalogCommand);
end;

{ The row Enter runs when none is selected: the best direct hit, else the first row of the first group. }
function TDLSearchBox.FirstHit: TTreeNode;
var
  lNode: TTreeNode;
begin
  lNode := trvSearchResults.Items.GetFirstNode;
  while lNode <> nil do
  begin
    if lNode.Data <> nil then
      Exit(lNode);
    lNode := lNode.GetNextSibling;
  end;
  lNode := trvSearchResults.Items.GetFirstNode;
  Result := if lNode <> nil then lNode.GetFirstChild else nil;
end;

procedure TDLSearchBox.RunNode(pNode: TTreeNode);
var
  lCommand: TDLCatalogCommand;
begin
  if pNode = nil then
    Exit;
  if pNode.Data = nil then
  begin
    pNode.Expanded := not pNode.Expanded;  // a group: open or close it
    Exit;
  end;
  lCommand := RowAt(NativeInt(pNode.Data) - 1);
  ClearBox;
  if Assigned(FOnRun) then
    FOnRun(Self, lCommand);
end;

procedure TDLSearchBox.edtSearchChange(Sender: TObject);
begin
  Fill;
end;

procedure TDLSearchBox.edtSearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  lNode: TTreeNode;
begin
  case Key of
    VK_RETURN:
      begin
        lNode := trvSearchResults.Selected;
        if lNode = nil then
          lNode := FirstHit;
        RunNode(lNode);
        Key := 0;
      end;
    VK_DOWN:
      if trvSearchResults.Visible then
      begin
        lNode := FirstHit;
        if lNode <> nil then
          trvSearchResults.Selected := lNode;
        trvSearchResults.SetFocus;
        Key := 0;
      end;
    VK_ESCAPE:
      begin
        ClearBox;
        Key := 0;
      end;
  end;
end;

procedure TDLSearchBox.trvSearchResultsKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_RETURN:
      begin
        RunNode(trvSearchResults.Selected);
        Key := 0;
      end;
    VK_ESCAPE:
      begin
        ClearBox;
        edtSearch.SetFocus;
        Key := 0;
      end;
  end;
end;

procedure TDLSearchBox.trvSearchResultsDblClick(Sender: TObject);
begin
  RunNode(trvSearchResults.Selected);
end;

end.
