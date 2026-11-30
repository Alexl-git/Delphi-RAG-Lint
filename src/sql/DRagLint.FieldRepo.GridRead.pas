unit DRagLint.FieldRepo.GridRead;

{ drag-lint 1.60 lane FR-READ -- the DFM side of `repo read-grid` (PLAN-160 item 5; owner defaults Q160-3 A and
  Q160-6 A): the columns of the TcxGridDBTableView and TDBGrid views of one text DFM, as rows of the repository grid
  model (DRagLint.FieldRepo.GridModel): Caption, FieldName, Width, editor class and its Properties.* lines, the event
  NAMES of each column, and which columns are unbound (no field, or a field the dataset does not have).
  Only the DFM is read here; the repository side (tables, change set, apply) is DRagLint.FieldRepo.GridReadPlan.
  Banded / layout / card views and event code bodies are 1.61 (Q160-3 A).
  Tests: tests\fieldrepo\GridReadTests.dpr (runner tests\autotest\run_v160_FRREAD_gridread.ps1). }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.GridModel;

type
  /// <summary>Raised when the form cannot be read for a grid read: the view named by --from is missing, is not a
  /// TcxGridDBTableView or TDBGrid, or belongs to a frame instance.</summary>
  /// <remarks>A DFM the parser cannot read raises EDfmWriteError (DRagLint.FieldRepo.DfmWrite) instead.</remarks>
  EFrGridReadError = class(Exception);

  /// <summary>One grid view (or TDBGrid) of a form with the columns read from it.</summary>
  /// <remarks>A value type. Columns[i].Column.FormName / ViewName are the form and view names; ColumnIndex is the
  /// 0-based DFM order; Column.TableName is TableName.</remarks>
  TFrGridReadView = record
    /// <summary>Component name of the view (TDBGrid: the grid).</summary>
    ViewName: string;
    /// <summary>The view class.</summary>
    ViewClass: TFrGridViewClass;
    /// <summary>The DataSource the view names (`DataController.DataSource` / `DataSource`); '' = none.</summary>
    DataSource: string;
    /// <summary>The DataSet of that data source when it is a component of this DFM; '' otherwise.</summary>
    Dataset: string;
    /// <summary>The repository table the dataset maps to; '' = unknown (set by the plan, not by the DFM read).</summary>
    TableName: string;
    /// <summary>The FieldName of every persistent field of the dataset in DFM order; nil = the dataset has none in
    /// this DFM (then the repository decides which columns are unbound).</summary>
    DatasetFields: TArray<string>;
    /// <summary>The columns in DFM order.</summary>
    Columns: TArray<TFrGridColumnInfo>;
  end;

  /// <summary>What a grid read found in one DFM.</summary>
  TFrGridReadForm = record
    /// <summary>Absolute path of the DFM.</summary>
    DfmFile: string;
    /// <summary>The DFM root object name (FORM_NAME).</summary>
    FormName: string;
    /// <summary>SHA-2 of the DFM bytes; part of the plan id.</summary>
    DfmHash: string;
    /// <summary>The view the read was asked for ('' = every view).</summary>
    ViewFilter: string;
    /// <summary>The views in DFM order.</summary>
    Views: TArray<TFrGridReadView>;
    /// <summary>What the read left out and why (one line each).</summary>
    Warnings: TArray<string>;
  end;

/// <summary>Reads the TcxGridDBTableView and TDBGrid columns of a text DFM.</summary>
/// <param name="pDfmBytes">The bytes of the text DFM.</param>
/// <param name="pDfmFile">Its path (absolute, for messages and TFrGridReadForm.DfmFile).</param>
/// <param name="pViewName">'' = every TcxGridDBTableView and TDBGrid of the form ("Read from All Grids on This
/// Form"); else that one view or grid ("Read from Grid or Layout"), compared case-insensitively.</param>
/// <returns>The views in DFM order. Per column: COLUMN_NAME (TDBGrid: `Columns[i]`), FIELD_NAME
/// (DataBinding.FieldName / FieldName), Caption (Caption / Title.Caption), Width, PropertiesClassName and the
/// Properties.* lines (TDfmDocument.TryEditor form; TDBGrid: none), the events (props whose last segment is `On` +
/// a capital, Properties.OnX included, with an identifier value) in DFM order. A column is unbound when it has no
/// field, or when the dataset has persistent fields in this DFM and none of them has the column's field; its
/// FIELD_NAME is then the entry name (the field it names, else the column name without the view name in front) and
/// its kind is graphic when it has OnCustomDrawCell, else text. With pViewName = '' views of a frame instance
/// (`inline`) and of other view classes are skipped (a warning says so).</returns>
/// <exception cref="EFrGridReadError">pViewName is not in the DFM, is not a TcxGridDBTableView / TDBGrid, or is in
/// a frame instance.</exception>
/// <exception cref="EDfmWriteError">The DFM is not a text DFM the parser reads.</exception>
/// <remarks>Pure: reads no file and no repository. Thread-safe (no shared state).</remarks>
function ReadGridForm(const pDfmBytes: TBytes; const pDfmFile, pViewName: string): TFrGridReadForm;

/// <summary>The unbound kind a column's events imply (Q160-6 A).</summary>
/// <param name="pEvents">The column's events.</param>
/// <returns>fukGraphic when an event is OnCustomDrawCell, else fukText.</returns>
function UnboundKindOfEvents(const pEvents: TArray<TFrColumnEvent>): TFrUnboundKind;

implementation

uses
  System.StrUtils,
  System.Hash,
  DRagLint.FieldRepo.DfmWrite;

const
  CLASS_CX_VIEW = 'TcxGridDBTableView';
  CLASS_DB_GRID = 'TDBGrid';
  KIND_INLINE = 'inline';
  PROP_CX_FIELD = 'DataBinding.FieldName';
  PROP_CX_CAPTION = 'Caption';
  PROP_WIDTH = 'Width';
  PROP_CX_SOURCE = 'DataController.DataSource';
  PROP_DB_SOURCE = 'DataSource';
  PROP_DATASET = 'DataSet';
  PROP_FIELD_NAME = 'FieldName';
  PROP_DB_COLUMNS = 'Columns';
  PROP_DB_TITLE = 'Title.Caption';
  EVENT_PREFIX = 'On';
  EVENT_DRAW_CELL = 'OnCustomDrawCell';
  WORD_ITEM = 'item';
  WORD_END = 'end';
  LIST_CLOSE = '>';
  CONTINUATION = '+';

{ The entry name of an unbound column without a field: its name without the view name in front, when something is
  left. }
function UnboundEntryName(const pViewName, pColumnName: string): string;
begin
  Result := pColumnName;
  if (Length(pColumnName) > Length(pViewName)) and StartsText(pViewName, pColumnName) then
    Result := pColumnName.Substring(Length(pViewName));
end;

function UnboundKindOfEvents(const pEvents: TArray<TFrColumnEvent>): TFrUnboundKind;
var
  VEvent: TFrColumnEvent;
begin
  for VEvent in pEvents do
    if SameText(VEvent.Event, EVENT_DRAW_CELL) then
      Exit(fukGraphic);
  Result := fukText;
end;

{ An event property: the last segment is On + a capital, the value an identifier. }
function IsEventProp(const pName, pValue: string): Boolean;
var
  VLast: string;
begin
  VLast := pName.Substring(pName.LastIndexOf('.') + 1);
  Result := (Length(VLast) > Length(EVENT_PREFIX)) and VLast.StartsWith(EVENT_PREFIX)
    and CharInSet(VLast[Length(EVENT_PREFIX) + 1], ['A'..'Z']) and IsValidIdent(pValue)
    and not MatchText(pValue, ['True', 'False', 'nil']);
end;

function InFrameInstance(pDoc: TDfmDocument; pObject: Integer): Boolean;
var
  VParent: Integer;
begin
  VParent := pDoc.Objects[pObject].Parent;
  while VParent > 0 do
  begin
    if SameText(pDoc.Objects[VParent].Kind, KIND_INLINE) then
      Exit(True);
    VParent := pDoc.Objects[VParent].Parent;
  end;
  Result := False;
end;

function PropText(pDoc: TDfmDocument; pObject: Integer; const pName: string): string;
begin
  if not pDoc.TryProp(pObject, pName, Result) then
    Result := '';
  Result := Trim(Result);
end;

function PropInt(pDoc: TDfmDocument; pObject: Integer; const pName: string): Integer;
begin
  Result := StrToIntDef(PropText(pDoc, pObject, pName), 0);
end;

{ The dataset of a data source of this DFM, and the FieldName of its persistent fields. }
procedure ReadDataset(pDoc: TDfmDocument; var pView: TFrGridReadView);
var
  VSource, VSet, VI: Integer;
  VField: string;
begin
  pView.Dataset := '';
  pView.DatasetFields := nil;
  VSource := if pView.DataSource = '' then -1 else pDoc.FindObject(pView.DataSource, '');
  if VSource < 0 then
    Exit;
  pView.Dataset := PropText(pDoc, VSource, PROP_DATASET);
  VSet := if pView.Dataset = '' then -1 else pDoc.FindObject(pView.Dataset, '');
  if VSet < 0 then
  begin
    pView.Dataset := '';
    Exit;
  end;
  for VI := VSet + 1 to High(pDoc.Objects) do
    if (pDoc.Objects[VI].Parent = VSet) and pDoc.TryProp(VI, PROP_FIELD_NAME, VField) and (VField <> '') then
      pView.DatasetFields := pView.DatasetFields + [VField];
end;

function HasField(const pFields: TArray<string>; const pName: string): Boolean;
var
  VName: string;
begin
  for VName in pFields do
    if SameText(VName, pName) then
      Exit(True);
  Result := False;
end;

{ Unbound by the DFM alone: no field, or a field the dataset's persistent fields lack. }
procedure ClassifyColumn(const pView: TFrGridReadView; var pColumn: TFrGridColumnInfo);
var
  VUnbound: Boolean;
begin
  VUnbound := (pColumn.Column.FieldName = '') or
    ((pView.DatasetFields <> nil) and not HasField(pView.DatasetFields, pColumn.Column.FieldName));
  if not VUnbound then
    Exit;
  pColumn.UnboundKind := if pColumn.ViewClass = fgvDBGrid then fukText else UnboundKindOfEvents(pColumn.Events);
  if pColumn.Column.FieldName = '' then
    pColumn.Column.FieldName := if pColumn.ViewClass = fgvDBGrid then ''
      else UnboundEntryName(pView.ViewName, pColumn.Column.ColumnName);
end;

function NewColumn(const pFormName: string; const pView: TFrGridReadView): TFrGridColumnInfo;
begin
  Result := Default(TFrGridColumnInfo);
  Result.Column.FormName := pFormName;
  Result.Column.ViewName := pView.ViewName;
  Result.Column.ColumnIndex := Length(pView.Columns);
  Result.ViewClass := pView.ViewClass;
end;

procedure ReadCxColumns(pDoc: TDfmDocument; pViewObject: Integer; const pFormName: string; var pView: TFrGridReadView);
var
  VI: Integer;
  VColumn: TFrGridColumnInfo;
  VProp: TDfmwProp;
  VEvent: TFrColumnEvent;
  VClass, VProps: string;
begin
  for VI := pViewObject + 1 to High(pDoc.Objects) do
  begin
    if pDoc.Objects[VI].Parent <> pViewObject then
      Continue;
    VColumn := NewColumn(pFormName, pView);
    VColumn.Column.ColumnName := pDoc.Objects[VI].Name;
    VColumn.Column.FieldName := PropText(pDoc, VI, PROP_CX_FIELD);
    VColumn.Caption := PropText(pDoc, VI, PROP_CX_CAPTION);
    VColumn.Width := PropInt(pDoc, VI, PROP_WIDTH);
    if pDoc.TryEditor(VI, VClass, VProps) then
    begin
      VColumn.Column.PropertiesClassName := VClass;
      VColumn.Column.Properties := VProps;
    end;
    for VProp in pDoc.Objects[VI].Props do
    begin
      VEvent.Event := VProp.Name;
      VEvent.Handler := PropText(pDoc, VI, VProp.Name);
      if IsEventProp(VEvent.Event, VEvent.Handler) then
        VColumn.Events := VColumn.Events + [VEvent];
    end;
    ClassifyColumn(pView, VColumn);
    pView.Columns := pView.Columns + [VColumn];
  end;
end;

{ The value of one `Name = value` line of a collection item, with its continuation lines. }
function ItemValue(const pLines: TArray<string>; var pLine: Integer; const pFirst: string): string;
var
  VOpen: Char;
  VClose: string;
begin
  Result := pFirst;
  if (Result = '') and (pLine < High(pLines)) then
  begin
    { a long string starts on the line after `Name =` }
    Inc(pLine);
    Result := Trim(pLines[pLine]);
  end;
  if Result.EndsWith(CONTINUATION) then
  begin
    while Result.EndsWith(CONTINUATION) and (pLine < High(pLines)) do
    begin
      Inc(pLine);
      Result := Result + sLineBreak + Trim(pLines[pLine]);
    end;
    Exit;
  end;
  if Result = '' then
    Exit;
  VOpen := Result[1];
  VClose := if VOpen = '(' then ')' else if VOpen = '{' then '}' else '';
  if VClose = '' then
    Exit;
  while (not Result.EndsWith(VClose)) and (pLine < High(pLines)) do
  begin
    Inc(pLine);
    Result := Result + sLineBreak + Trim(pLines[pLine]);
  end;
end;

{ `Columns = < item ... end item ... end>`: the props of each item, Name=value pairs in DFM order. }
function CollectionItems(const pRaw: string): TArray<TArray<TArray<string>>>;
var
  VLines: TArray<string>;
  VLine: Integer;
  VText, VName: string;
  VItem: TArray<TArray<string>>;
  VInItem: Boolean;
  VEq: Integer;
begin
  Result := nil;
  VItem := nil;
  VInItem := False;
  VLines := pRaw.Replace(#13, '').Split([#10]);
  VLine := 0;
  while VLine <= High(VLines) do
  begin
    VText := Trim(VLines[VLine]);
    if VText.StartsWith('<') then
      VText := Trim(VText.Substring(1));
    if SameText(VText, WORD_ITEM) then
    begin
      VInItem := True;
      VItem := nil;
    end
    else if VInItem and (SameText(VText, WORD_END) or SameText(VText, WORD_END + LIST_CLOSE)) then
    begin
      Result := Result + [VItem];
      VInItem := False;
    end
    else if VInItem then
    begin
      VEq := VText.IndexOf('=');
      if VEq > 0 then
      begin
        VName := Trim(VText.Substring(0, VEq));
        VItem := VItem + [[VName, ItemValue(VLines, VLine, Trim(VText.Substring(VEq + 1)))]];
      end;
    end;
    Inc(VLine);
  end;
end;

function ItemProp(const pItem: TArray<TArray<string>>; const pName: string): string;
var
  VPair: TArray<string>;
begin
  for VPair in pItem do
    if SameText(VPair[0], pName) then
      Exit(Trim(DfmLiteralText(VPair[1])));
  Result := '';
end;

procedure ReadDbGridColumns(pDoc: TDfmDocument; pGrid: Integer; const pFormName: string; var pView: TFrGridReadView);
var
  VRaw: string;
  VItem: TArray<TArray<string>>;
  VColumn: TFrGridColumnInfo;
  VIdx: Integer;
begin
  VIdx := -1;
  if not pDoc.TryProp(pGrid, PROP_DB_COLUMNS, VRaw) then
    Exit;
  for VItem in CollectionItems(VRaw) do
  begin
    Inc(VIdx);
    VColumn := NewColumn(pFormName, pView);
    VColumn.Column.ColumnName := PROP_DB_COLUMNS + '[' + IntToStr(VIdx) + ']';
    VColumn.Column.FieldName := ItemProp(VItem, PROP_FIELD_NAME);
    VColumn.Caption := ItemProp(VItem, PROP_DB_TITLE);
    VColumn.Width := StrToIntDef(ItemProp(VItem, PROP_WIDTH), 0);
    ClassifyColumn(pView, VColumn);
    pView.Columns := pView.Columns + [VColumn];
  end;
end;

function ViewOfObject(pDoc: TDfmDocument; pObject: Integer; const pFormName: string): TFrGridReadView;
begin
  Result := Default(TFrGridReadView);
  Result.ViewName := pDoc.Objects[pObject].Name;
  FrViewClassFromName(pDoc.Objects[pObject].ObjClass, Result.ViewClass);
  Result.DataSource := PropText(pDoc, pObject, if Result.ViewClass = fgvDBGrid then PROP_DB_SOURCE else PROP_CX_SOURCE);
  ReadDataset(pDoc, Result);
  if Result.ViewClass = fgvDBGrid then
    ReadDbGridColumns(pDoc, pObject, pFormName, Result)
  else
    ReadCxColumns(pDoc, pObject, pFormName, Result);
end;

function IsSliceClass(const pClass: string): Boolean;
begin
  Result := SameText(pClass, CLASS_CX_VIEW) or SameText(pClass, CLASS_DB_GRID);
end;

{ A grid view class outside the 1.60 slice: another TcxGrid*View, e.g. banded or layout (1.61). }
function IsOtherViewClass(const pClass: string): Boolean;
begin
  Result := StartsText('TcxGrid', pClass) and EndsText('View', pClass) and not IsSliceClass(pClass);
end;

procedure CheckNamedView(pDoc: TDfmDocument; pObject: Integer; const pDfmFile, pViewName: string);
begin
  if pObject < 0 then
    raise EFrGridReadError.Create(pDfmFile + ': no grid view or grid ' + pViewName);
  if not IsSliceClass(pDoc.Objects[pObject].ObjClass) then
    raise EFrGridReadError.Create(pDfmFile + ': ' + pViewName + ' is a ' + pDoc.Objects[pObject].ObjClass +
      '; 1.60 reads TcxGridDBTableView and TDBGrid (banded and layout views arrive in 1.61)');
  if InFrameInstance(pDoc, pObject) then
    raise EFrGridReadError.Create(pDfmFile + ': ' + pViewName + ' belongs to a frame instance: read the DFM of the frame');
end;

function ReadGridForm(const pDfmBytes: TBytes; const pDfmFile, pViewName: string): TFrGridReadForm;
var
  VDoc: TDfmDocument;
  VI, VNamed: Integer;
  VClass: string;
  VHash: THashSHA2;
begin
  Result := Default(TFrGridReadForm);
  Result.DfmFile := pDfmFile;
  Result.ViewFilter := pViewName;
  VHash := THashSHA2.Create;
  VHash.Update(pDfmBytes);
  Result.DfmHash := VHash.HashAsString;
  VDoc := TDfmDocument.Create(pDfmBytes, pDfmFile);
  try
    if Length(VDoc.Objects) = 0 then
      Exit;
    Result.FormName := VDoc.Objects[0].Name;
    if pViewName <> '' then
    begin
      VNamed := VDoc.FindObject(pViewName, '');
      CheckNamedView(VDoc, VNamed, pDfmFile, pViewName);
      Result.Views := [ViewOfObject(VDoc, VNamed, Result.FormName)];
      Exit;
    end;
    for VI := 1 to High(VDoc.Objects) do
    begin
      VClass := VDoc.Objects[VI].ObjClass;
      if IsSliceClass(VClass) and InFrameInstance(VDoc, VI) then
        Result.Warnings := Result.Warnings + [VDoc.Objects[VI].Name + ' (' + VClass +
          ') is in a frame instance: not read (read the DFM of the frame)']
      else if IsSliceClass(VClass) then
        Result.Views := Result.Views + [ViewOfObject(VDoc, VI, Result.FormName)]
      else if IsOtherViewClass(VClass) then
        Result.Warnings := Result.Warnings + [VDoc.Objects[VI].Name + ' (' + VClass +
          ') not read: 1.60 reads TcxGridDBTableView and TDBGrid']
    end;
  finally
    VDoc.Free;
  end;
end;

end.
