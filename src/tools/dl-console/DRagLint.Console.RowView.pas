unit DRagLint.Console.RowView;

/// <summary>A list control for a TDLResultSet: owner data, a double click or Enter opens the row.</summary>
/// <remarks>Main thread only.</remarks>

interface

uses
  System.Classes,
  Vcl.ComCtrls,
  Vcl.Controls,
  DRagLint.Console.Results;

type
  /// <summary>Opens a row.</summary>
  /// <param name="pRow">The row; its FileName may be '' (a symbol without a known place).</param>
  TDLRowProc = reference to procedure(const pRow: TDLResultRow);

  /// <summary>The list.</summary>
  TDLRowView = class(TListView)
  strict private
    FAll: TDLResultSet;
    FSet: TDLResultSet;  { what is shown: FAll through the filter }
    FFilter: string;
    FCommand: string;
    FOnOpenRow: TDLRowProc;
    procedure OpenSelected;
    procedure SetFilter(const pText: string);
    procedure ApplyFilter;
    function GetShownCount: Integer;
    function GetTotalCount: Integer;
  protected
    /// <summary>Fills the cells of one row on demand.</summary>
    /// <param name="Item">The row asked for.</param>
    /// <param name="Request">What the control asks.</param>
    /// <returns>True.</returns>
    function OwnerDataFetch(Item: TListItem; Request: TItemRequest): Boolean; override;
    /// <summary>Opens the row under the cursor.</summary>
    procedure DblClick; override;
    /// <summary>Enter opens the selected row; Ctrl+C copies the selected rows, cells separated by tabs.</summary>
    /// <param name="Key">The key.</param>
    /// <param name="Shift">The shift state.</param>
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    /// <summary>Creates an empty list in report style.</summary>
    /// <param name="AOwner">The owner.</param>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Shows a set.</summary>
    /// <param name="pSet">Columns and rows; the control keeps them.</param>
    /// <param name="pCommand">The command line that answered; '' when none.</param>
    procedure ShowSet(const pSet: TDLResultSet; const pCommand: string);
    /// <summary>The selected row.</summary>
    /// <param name="pRow">The row.</param>
    /// <returns>False when none is selected.</returns>
    function SelectedRow(out pRow: TDLResultRow): Boolean;
    /// <summary>Shows only the rows that have this text in one of their cells, upper and lower case alike; '' = all.</summary>
    property Filter: string read FFilter write SetFilter;
    /// <summary>The rows that pass the filter.</summary>
    property ShownCount: Integer read GetShownCount;
    /// <summary>All rows.</summary>
    property TotalCount: Integer read GetTotalCount;
    /// <summary>The command line behind the rows.</summary>
    property Command: string read FCommand;
    /// <summary>Raised by a double click or Enter.</summary>
    property OnOpenRow: TDLRowProc read FOnOpenRow write FOnOpenRow;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Winapi.CommCtrl,
  Winapi.Windows,
  Vcl.Clipbrd;

const
  COLUMN_WIDTH = 150;
  WIDE_COLUMN = 420;
  NARROW_COLUMN = 60;
  TITLE_LINE = 'Line';
  START_LINE = 'start_line';

constructor TDLRowView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  ViewStyle := vsReport;
  OwnerData := True;
  ReadOnly := True;
  RowSelect := True;
  MultiSelect := True;
  HideSelection := False;
end;

procedure TDLRowView.ShowSet(const pSet: TDLResultSet; const pCommand: string);
var
  Title: string;
  Column: TListColumn;
begin
  Items.BeginUpdate;
  try
    Items.Count := 0;
    FAll := pSet;
    FSet.Columns := pSet.Columns;
    FSet.Rows := nil;
    FCommand := pCommand;
    Columns.Clear;
    for Title in FSet.Columns do
    begin
      Column := Columns.Add;
      Column.Caption := Title;
      Column.Width := ScaleValue(if SameText(Title, TITLE_LINE) or SameText(Title, START_LINE) then NARROW_COLUMN
        else if SameText(Title, 'File') or SameText(Title, 'path') or SameText(Title, 'message') then WIDE_COLUMN else COLUMN_WIDTH);
    end;
  finally
    Items.EndUpdate;
  end;
  ApplyFilter;
end;

procedure TDLRowView.SetFilter(const pText: string);
begin
  if SameText(pText, FFilter) then
    Exit;
  FFilter := pText;
  ApplyFilter;
end;

procedure TDLRowView.ApplyFilter;
var
  Row: TDLResultRow;
  Count: Integer;
begin
  ClearSelection;
  if FFilter = '' then
    FSet.Rows := FAll.Rows
  else
  begin
    FSet.Rows := nil; { never write into the array FAll shares }
    SetLength(FSet.Rows, Length(FAll.Rows));
    Count := 0;
    for Row in FAll.Rows do
      if string.Join(#9, Row.Cells).ToLower.Contains(FFilter.ToLower) then
      begin
        FSet.Rows[Count] := Row;
        Inc(Count);
      end;
    SetLength(FSet.Rows, Count);
  end;
  Items.Count := Length(FSet.Rows);
  Invalidate;
end;

function TDLRowView.GetShownCount: Integer;
begin
  Result := Length(FSet.Rows);
end;

function TDLRowView.GetTotalCount: Integer;
begin
  Result := Length(FAll.Rows);
end;

function TDLRowView.OwnerDataFetch(Item: TListItem; Request: TItemRequest): Boolean;
var
  I: Integer;
begin
  Result := True;
  if (Item.Index < 0) or (Item.Index >= Length(FSet.Rows)) or (FSet.Rows[Item.Index].Cells = nil) then
    Exit;
  Item.Caption := FSet.Rows[Item.Index].Cells[0];
  for I := 1 to High(FSet.Rows[Item.Index].Cells) do
    Item.SubItems.Add(FSet.Rows[Item.Index].Cells[I]);
end;

function TDLRowView.SelectedRow(out pRow: TDLResultRow): Boolean;
begin
  Result := (ItemIndex >= 0) and (ItemIndex < Length(FSet.Rows));
  if Result then
    pRow := FSet.Rows[ItemIndex];
end;

procedure TDLRowView.OpenSelected;
var
  Row: TDLResultRow;
begin
  if Assigned(FOnOpenRow) and SelectedRow(Row) then
    FOnOpenRow(Row);
end;

procedure TDLRowView.DblClick;
begin
  inherited;
  OpenSelected;
end;

procedure TDLRowView.KeyDown(var Key: Word; Shift: TShiftState);
var
  I: Integer;
  Text: string;
begin
  inherited;
  if Key = VK_RETURN then
  begin
    OpenSelected;
    Key := 0;
  end
  else if (Key = Ord('C')) and (Shift = [ssCtrl]) then
  begin
    Text := '';
    for I := 0 to High(FSet.Rows) do
      if (ListView_GetItemState(Handle, I, LVIS_SELECTED) <> 0) then
        Text := Text + string.Join(#9, FSet.Rows[I].Cells) + sLineBreak;  // dl:ok concat-in-loop@05ae -- REVIEWED 2026-12-25 CONSOLE27: the rows a user selected for the clipboard
    if Text <> '' then
      Clipboard.AsText := Text;
    Key := 0;
  end;
end;

end.