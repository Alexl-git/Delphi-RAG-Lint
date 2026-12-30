unit DRagLint.FieldRepo.CaptionSources;

{ drag-lint 2.14 (lane CAPTIONS314): every place of a form that shows a caption for a database field, besides the
  DisplayLabel of a persistent field: the columns of grids and trees of any family, the caption of a data-aware control
  itself (a check box), the label beside or above an edit, the layout item around it, and a DisplayLabel or Caption the
  unit sets with a literal. Pure: rows of a parsed DFM and the text of a unit in, records out. Which table the field
  belongs to is found by the caller (DRagLint.FieldRepo.DfmReadPlan). }

interface

uses
  System.SysUtils,
  DRagLint.Core.Model;

type
  /// <summary>What shows the caption.</summary>
  /// <remarks>cskGrid = a grid, tree or card column; cskControl = the data-aware control's own Caption; cskLabel = a label
  /// that names the control (FocusControl), stands left of it or above it; cskLayout = the layout item of the control;
  /// cskCode = a literal the unit assigns to DisplayLabel.</remarks>
  TCaptionSourceKind = (cskGrid, cskControl, cskLabel, cskLayout, cskCode);

  /// <summary>One caption a form shows for a field.</summary>
  /// <remarks>Exactly one of DataSource, DataSet, TableName says where the field is from.</remarks>
  TCaptionSource = record
    /// <summary>What shows it.</summary>
    Kind: TCaptionSourceKind;
    /// <summary>The data source as written (dsX or dmX.dsX); '' = none.</summary>
    DataSource: string;
    /// <summary>The dataset as written (cskCode: tblX or dmX.tblX); '' = none.</summary>
    DataSet: string;
    /// <summary>The table an FDGridProvider view names itself (DescribeKey), upper case; '' = none.</summary>
    TableName: string;
    /// <summary>The field as written. For cskCode '' when FieldComponent is known instead.</summary>
    FieldName: string;
    /// <summary>cskCode only: the persistent field component (tblXQTY or dmX.tblXQTY); '' = FieldName is known.</summary>
    FieldComponent: string;
    /// <summary>The caption, without the accelerator mark and the colon or = at its end.</summary>
    Caption: string;
    /// <summary>The grid view, or the parent of the control.</summary>
    Owner: string;
    /// <summary>The column, the control, or the assigned component.</summary>
    Component: string;
    /// <summary>1-based line of the DFM (cskCode: of the unit).</summary>
    Line: Integer;
    /// <summary>True for a column of a cxGrid table or banded view: `repo reconcile` counts these columns already.</summary>
    InView: Boolean;
  end;

  /// <summary>The value of a top-level property of an object; a list is its lines.</summary>
  /// <param name="pObject">Index of the object.</param>
  /// <param name="pName">Property name.</param>
  /// <returns>The value; '' = not stated.</returns>
  TCaptionPropFunc = reference to function(pObject: Integer; const pName: string): string;

/// <summary>The captions one DFM shows for fields.</summary>
/// <param name="pObjects">The objects of the DFM in file order.</param>
/// <param name="pProps">The property rows of the DFM (the items of a TDBGrid Columns collection are read from them).</param>
/// <param name="pProp">Reads one property.</param>
/// <returns>The captions in file order; a caption that says nothing (IsPlaceholderCaption) is left out.</returns>
/// <remarks>A label belongs to one control only: FocusControl first, then the nearest control right of it in the same row
/// with nothing between, then a control below it that has no label yet. A label close behind another control and no
/// closer to the next one (`[12] Hrs. [30]`) is a unit, not a caption.</remarks>
function ReadCaptionSources(const pObjects: TArray<TDfmObjectRow>; const pProps: TArray<TDfmPropertyRow>;
  const pProp: TCaptionPropFunc): TArray<TCaptionSource>;

/// <summary>The literals a unit assigns to a DisplayLabel.</summary>
/// <param name="pUnitText">Source of the unit.</param>
/// <returns>`tblXQTY.DisplayLabel := 'Pcs'` and `tblX.FieldByName('QTY').DisplayLabel := 'Pcs'`; a value that is no single
/// literal is left out, and so is every field that gets two different literals: the caption depends on the program then.</returns>
/// <remarks>Comments are not read.</remarks>
function ReadCodeCaptions(const pUnitText: string): TArray<TCaptionSource>;

/// <summary>The datasets a unit gives to a data source: `dsX.DataSet := Y`.</summary>
/// <param name="pUnitText">Source of the unit.</param>
/// <param name="pDataSource">Component name of the data source.</param>
/// <returns>The right sides as written (tblX, dmX.tblX), each once; nil itself is left out.</returns>
/// <remarks>Comments are not read.</remarks>
function DatasetsGivenTo(const pUnitText, pDataSource: string): TArray<string>;

implementation

uses
  System.Math,
  System.StrUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DRagLint.FieldRepo.CaptionRule,
  DRagLint.FieldRepo.HandlersRegions;

const
  FIELD_PROPERTIES: array[0..3] of string = ('DataBinding.FieldName', 'DataBinding.DataField', 'DataField', 'FieldName');
  SOURCE_PROPERTIES: array[0..2] of string = ('DataBinding.DataSource', 'DataController.DataSource', 'DataSource');
  CAPTION_PROPERTIES: array[0..2] of string = ('Caption', 'Caption.Text', 'Properties.Caption');
  COLUMN_SUFFIXES: array[0..2] of string = ('Column', 'Item', 'Row');
  LABEL_SUFFIXES: array[0..1] of string = ('Label', 'StaticText');
  { Classes a label is not separated by: decoration and containers behind the controls. }
  BACKGROUND_SUFFIXES: array[0..4] of string = ('Bevel', 'Image', 'Shape', 'Panel', 'GroupBox');
  TABLE_VIEWS: array[0..1] of string = ('TcxGridDBTableView', 'TcxGridDBBandedTableView');
  FIELD_CLASS_SUFFIX = 'Field';
  DATA_AWARE = 'DB';
  INFOPOWER = 'wwDB';
  PROP_COLUMNS = 'Columns';
  PROP_SELECTED = 'Selected.Strings';
  PROP_LAYOUT_TEXT = 'CaptionOptions.Text';
  PROP_DESCRIBE_KEY = 'DescribeKey';
  TABLE_PART = 'TABLE=';
  KIND_ITEM = 'item';
  SELECTED_CAPTION = 2;      // field TAB width TAB caption of a TwwDBGrid line
  CHAR_WIDTH = 6;            // a label that sizes itself states no Width
  LABEL_HEIGHT = 15;
  CONTROL_HEIGHT = 21;
  CONTROL_WIDTH = 60;
  MAX_GAP = 220;             // a label column left of an edit column
  MAX_OVERLAP = 8;           // the estimated width may reach into the control
  MAX_OFF_ROW = 10;          // distance of the middles of a label and a control of one row
  ROW_EDGE = 3;
  MAX_ABOVE = 10;
  ABOVE_OVERLAP = 5;         // a label with room below its text
  MAX_ABOVE_LEFT = 12;
  NONE = -1;
  { On blanked source: strings and comments are spaces, the literal is read from the original text at the same place. }
  PAT_LABEL = '(?<![\w.])((?:\w+\s*\.\s*)?\w+)\s*(?:\.\s*FieldByName\s*\(([^()]*)\)\s*)?\.\s*DisplayLabel\s*:=([^;]*);';
  PAT_DATASET = '(?<![\w.])(?:Self\s*\.\s*)?%s\s*\.\s*DataSet\s*:=\s*((?:\w+\s*\.\s*)?\w+)\s*;';
  GROUP_NAME = 1;
  GROUP_ARGUMENT = 2;
  GROUP_VALUE = 3;

type
  TBox = record
    Left, Top, Width, Height: Integer;
    HasPlace: Boolean;
    HasWidth: Boolean;
    function Right: Integer;
    function Bottom: Integer;
    function Middle: Integer;
  end;

  TReader = class
  strict private
    FObjects: TArray<TDfmObjectRow>;
    FProps: TArray<TDfmPropertyRow>;
    FProp: TCaptionPropFunc;
    FParents: TArray<Integer>;
    FBoxes: TArray<TBox>;
    FLabels: TArray<Boolean>;
    FTaken: TArray<Boolean>;
    FLayouts: TDictionary<string, string>; // lower-case control -> text of its layout item
    FFocus: TDictionary<string, Integer>;  // lower-case control -> label with that FocusControl
    FResult: TArray<TCaptionSource>;
    procedure FindParents;
    procedure FindLayouts;
    function BoxOf(pObject: Integer): TBox;
    function FieldOf(pObject: Integer): string;
    function SourceNameOf(pObject: Integer): string;
    function TableOf(pObject: Integer): string;
    function OwnCaption(pObject: Integer): string;
    procedure Add(pKind: TCaptionSourceKind; pObject: Integer; const pField, pCaption: string);
    procedure ReadColumnItems(pObject: Integer);
    procedure ReadSelected(pObject: Integer);
    function Between(pLabel, pControl: Integer): Boolean;
    function IsUnitBehind(pLabel: Integer; pGap: Integer): Boolean;
    function LabelLeftOf(pControl: Integer): Integer;
    function LabelAbove(pControl: Integer): Integer;
  public
    constructor Create(const pObjects: TArray<TDfmObjectRow>; const pProps: TArray<TDfmPropertyRow>;
      const pProp: TCaptionPropFunc);
    destructor Destroy; override;
    function Run: TArray<TCaptionSource>;
  end;

function TBox.Right: Integer;
begin
  Result := Left + Width;
end;

function TBox.Bottom: Integer;
begin
  Result := Top + Height;
end;

function TBox.Middle: Integer;
begin
  Result := Top + Height div 2;
end;

function EndsWithOne(const pClass: string; const pSuffixes: array of string): Boolean;
var
  VI: Integer;
begin
  Result := False;
  for VI := 0 to High(pSuffixes) do
    if EndsText(pSuffixes[VI], pClass) then
      Exit(True);
end;

{ The text a user reads: no accelerator mark (&& is one &), no colon or = at the end. }
function CleanCaption(const pText: string): string;
const
  AMP = '&';
  KEPT = #1;
begin
  Result := pText.Replace(AMP + AMP, KEPT).Replace(AMP, '').Replace(KEPT, AMP);
  Result := NormaliseCaption(Result.Replace(#13, ' ').Replace(#10, ' ').Replace(#9, ' '));
  while Result.EndsWith(':') or Result.EndsWith('=') do
    Result := TrimRight(Result.Substring(0, Result.Length - 1));
end;

{ TReader }

constructor TReader.Create(const pObjects: TArray<TDfmObjectRow>; const pProps: TArray<TDfmPropertyRow>;
  const pProp: TCaptionPropFunc);
begin
  inherited Create;
  FObjects := pObjects;
  FProps := pProps;
  FProp := pProp;
  FLayouts := TDictionary<string, string>.Create;
  FFocus := TDictionary<string, Integer>.Create;
end;

destructor TReader.Destroy;
begin
  FFocus.Free;
  FLayouts.Free;
  inherited;
end;

procedure TReader.FindParents;
var
  VI, VUp: Integer;
begin
  SetLength(FParents, Length(FObjects));
  for VI := 0 to High(FObjects) do
  begin
    VUp := VI - 1;
    while (VUp >= 0) and (FObjects[VUp].Depth >= FObjects[VI].Depth) do
      VUp := FParents[VUp];
    FParents[VI] := VUp;
  end;
end;

function TReader.BoxOf(pObject: Integer): TBox;
var
  VLeft, VTop, VWidth: string;
begin
  VLeft := FProp(pObject, 'Left');
  VTop := FProp(pObject, 'Top');
  VWidth := FProp(pObject, 'Width');
  Result.HasPlace := (VLeft <> '') and (VTop <> '');
  Result.HasWidth := VWidth <> '';
  Result.Left := StrToIntDef(VLeft, 0);
  Result.Top := StrToIntDef(VTop, 0);
  if FLabels[pObject] then
  begin
    Result.Width := StrToIntDef(VWidth, CHAR_WIDTH * Length(CleanCaption(FProp(pObject, 'Caption'))));
    Result.Height := StrToIntDef(FProp(pObject, 'Height'), LABEL_HEIGHT);
  end
  else
  begin
    Result.Width := StrToIntDef(VWidth, CONTROL_WIDTH);
    Result.Height := StrToIntDef(FProp(pObject, 'Height'), CONTROL_HEIGHT);
  end;
end;

function TReader.FieldOf(pObject: Integer): string;
var
  VName: string;
begin
  Result := '';
  if EndsText(FIELD_CLASS_SUFFIX, FObjects[pObject].ClassName) then
    Exit;
  for VName in FIELD_PROPERTIES do
  begin
    Result := Trim(FProp(pObject, VName));
    if Result <> '' then
      Exit;
  end;
end;

{ The data source of the object, else of the nearest parent that names one (a column has it in its view or grid). }
function TReader.SourceNameOf(pObject: Integer): string;
var
  VAt: Integer;
  VName: string;
begin
  Result := '';
  VAt := pObject;
  while VAt >= 0 do
  begin
    for VName in SOURCE_PROPERTIES do
    begin
      Result := Trim(FProp(VAt, VName));
      if Result <> '' then
        Exit;
    end;
    VAt := FParents[VAt];
  end;
end;

{ TABLE=X of the DescribeKey of the view (FDGridProvider: no dataset at design time). }
function TReader.TableOf(pObject: Integer): string;
var
  VPart: string;
begin
  Result := '';
  if FParents[pObject] < 0 then
    Exit;
  for VPart in FProp(FParents[pObject], PROP_DESCRIBE_KEY).Split(['|']) do
    if StartsText(TABLE_PART, Trim(VPart)) then
      Exit(UpperCase(Trim(Trim(VPart).Substring(Length(TABLE_PART)))));
end;

function TReader.OwnCaption(pObject: Integer): string;
var
  VName: string;
begin
  Result := '';
  for VName in CAPTION_PROPERTIES do
  begin
    Result := FProp(pObject, VName);
    if Trim(Result) <> '' then
      Exit;
  end;
end;

procedure TReader.Add(pKind: TCaptionSourceKind; pObject: Integer; const pField, pCaption: string);
var
  VSource: TCaptionSource;
  VParent: Integer;
begin
  VSource := Default(TCaptionSource);
  VSource.Caption := CleanCaption(pCaption);
  if IsPlaceholderCaption(VSource.Caption) or SameText(VSource.Caption, FObjects[pObject].Name) then
    Exit;
  VSource.DataSource := SourceNameOf(pObject);
  if VSource.DataSource = '' then
    VSource.TableName := TableOf(pObject);
  if (VSource.DataSource = '') and (VSource.TableName = '') then
    Exit;
  VParent := FParents[pObject];
  VSource.Kind := pKind;
  VSource.FieldName := pField;
  VSource.Component := FObjects[pObject].Name;
  VSource.Owner := if VParent < 0 then '' else FObjects[VParent].Name;
  VSource.Line := FObjects[pObject].StartLine;
  VSource.InView := (pKind = cskGrid) and (VParent >= 0) and MatchText(FObjects[Max(VParent, 0)].ClassName, TABLE_VIEWS);
  FResult := FResult + [VSource];
end;

{ The items of `Columns = < item FieldName = 'X' Title.Caption = 'Y' end >` of a TDBGrid. }
procedure TReader.ReadColumnItems(pObject: Integer);
var
  VI, VAt: Integer;
  VField, VCaption: string;
begin
  for VI := 0 to High(FProps) do
    if (FProps[VI].ObjectOrdinal = pObject) and (FProps[VI].ValueKind = KIND_ITEM) and (FProps[VI].Parent >= 0)
      and SameText(FProps[FProps[VI].Parent].Name, PROP_COLUMNS) then
    begin
      VField := '';
      VCaption := '';
      VAt := VI + 1;
      while (VAt < Length(FProps)) and (FProps[VAt].Depth > FProps[VI].Depth) do
      begin
        if FProps[VAt].Parent = VI then
          if SameText(FProps[VAt].Name, 'FieldName') then
            VField := Trim(FProps[VAt].ValueText)
          else if SameText(FProps[VAt].Name, 'Title.Caption') then
            VCaption := FProps[VAt].ValueText;
        Inc(VAt);
      end;
      if VField <> '' then
        Add(cskGrid, pObject, VField, VCaption);
    end;
end;

{ The columns of a TwwDBGrid: `FIELD TAB width TAB caption TAB ...` per line. The parser gives every part between two
  #9 as an element of its own, so the elements of one line of the DFM are put together again. }
procedure TReader.ReadSelected(pObject: Integer);
var
  VI, VAt: Integer;
  VLine: string;
  VParts: TArray<string>;
  VText: TStringBuilder;
begin
  VText := TStringBuilder.Create;
  try
    for VI := 0 to High(FProps) do
      if (FProps[VI].ObjectOrdinal = pObject) and SameText(FProps[VI].Name, PROP_SELECTED) then
        for VAt := VI + 1 to High(FProps) do
        begin
          if FProps[VAt].Parent <> VI then
            Break;
          if FProps[VAt].StartLine <> FProps[VAt - 1].StartLine then
            VText.Append(#10);
          VText.Append(FProps[VAt].ValueText);
        end;
    for VLine in VText.ToString.Split([#10]) do
    begin
      VParts := VLine.Split([#9]);
      if Length(VParts) > SELECTED_CAPTION then
        Add(cskGrid, pObject, Trim(VParts[0]), VParts[SELECTED_CAPTION]);
    end;
  finally
    VText.Free;
  end;
end;

{ The layout item of each control and the label that names it. }
procedure TReader.FindLayouts;
var
  VI: Integer;
  VControl, VText: string;
begin
  for VI := 0 to High(FObjects) do
    if FLabels[VI] then
    begin
      VControl := LowerCase(FProp(VI, 'FocusControl'));
      if VControl <> '' then
        FFocus.TryAdd(VControl, VI);
    end
    else
    begin
      VText := FProp(VI, PROP_LAYOUT_TEXT);
      if (VText <> '') and not SameText(FProp(VI, 'CaptionOptions.Visible'), 'False') then
        FLayouts.AddOrSetValue(LowerCase(FProp(VI, 'Control')), VText);
    end;
end;
{ True when another control or label stands between the label and the control of its row. }
function TReader.Between(pLabel, pControl: Integer): Boolean;
var
  VI: Integer;
  VBox: TBox;
begin
  Result := False;
  for VI := 0 to High(FObjects) do
  begin
    if (VI = pLabel) or (VI = pControl) or (FParents[VI] <> FParents[pControl]) then
      Continue;
    VBox := FBoxes[VI];
    if not VBox.HasPlace or not (VBox.HasWidth or FLabels[VI]) or EndsWithOne(FObjects[VI].ClassName, BACKGROUND_SUFFIXES) then
      Continue;
    if (VBox.Left >= FBoxes[pLabel].Left) and (VBox.Left < FBoxes[pControl].Left)
      and (VBox.Top < FBoxes[pControl].Bottom - ROW_EDGE) and (VBox.Bottom > FBoxes[pControl].Top + ROW_EDGE) then
      Exit(True);
  end;
end;

{ A label right behind another data control and not closer to the next one is the unit of the first. }
function TReader.IsUnitBehind(pLabel: Integer; pGap: Integer): Boolean;
var
  VI, VGap: Integer;
begin
  Result := False;
  for VI := 0 to High(FObjects) do
  begin
    if (FParents[VI] <> FParents[pLabel]) or (not FBoxes[VI].HasWidth) or (FieldOf(VI) = '') then
      Continue;
    VGap := FBoxes[pLabel].Left - FBoxes[VI].Right;
    if InRange(VGap, -ROW_EDGE, Max(pGap, 0) + ROW_EDGE)
      and (Abs(FBoxes[VI].Middle - FBoxes[pLabel].Middle) <= MAX_OFF_ROW) then
      Exit(EndsText('.', Trim(FProp(pLabel, 'Caption'))));
  end;
end;

function TReader.LabelLeftOf(pControl: Integer): Integer;
var
  VI, VGap, VBest: Integer;
begin
  Result := NONE;
  VBest := MaxInt;
  for VI := 0 to High(FObjects) do
  begin
    if (not FLabels[VI]) or FTaken[VI] or (FParents[VI] <> FParents[pControl]) or (not FBoxes[VI].HasPlace) then
      Continue;
    VGap := FBoxes[pControl].Left - FBoxes[VI].Right;
    if (FBoxes[VI].Left >= FBoxes[pControl].Left) or not InRange(VGap, -MAX_OVERLAP, MAX_GAP) then
      Continue;
    if (VGap < VBest) and (Abs(FBoxes[VI].Middle - FBoxes[pControl].Middle) <= MAX_OFF_ROW) and (not Between(VI, pControl))
      and (not IsUnitBehind(VI, VGap)) then
    begin
      VBest := VGap;
      Result := VI;
    end;
  end;
end;

function TReader.LabelAbove(pControl: Integer): Integer;
var
  VI, VGap, VBest: Integer;
begin
  Result := NONE;
  VBest := MaxInt;
  for VI := 0 to High(FObjects) do
  begin
    if (not FLabels[VI]) or FTaken[VI] or (FParents[VI] <> FParents[pControl]) or (not FBoxes[VI].HasPlace) then
      Continue;
    VGap := FBoxes[pControl].Top - FBoxes[VI].Bottom;
    if InRange(VGap, -ABOVE_OVERLAP, MAX_ABOVE) and (VGap < VBest)
      and (Abs(FBoxes[VI].Left - FBoxes[pControl].Left) <= MAX_ABOVE_LEFT) then
    begin
      VBest := VGap;
      Result := VI;
    end;
  end;
end;

function TReader.Run: TArray<TCaptionSource>;
var
  VI, VLabel: Integer;
  VField, VText: string;
  VOpen, VRest: TArray<Integer>;
begin
  FindParents;
  SetLength(FLabels, Length(FObjects));
  SetLength(FTaken, Length(FObjects));
  SetLength(FBoxes, Length(FObjects));
  for VI := 0 to High(FObjects) do
  begin
    FLabels[VI] := EndsWithOne(FObjects[VI].ClassName, LABEL_SUFFIXES) and (not ContainsText(FObjects[VI].ClassName, DATA_AWARE))
      and (Trim(FProp(VI, 'Caption')) <> '');
    FBoxes[VI] := BoxOf(VI);
  end;
  FindLayouts;
  VOpen := nil;
  for VI := 1 to High(FObjects) do
  begin
    if ContainsText(FObjects[VI].ClassName, INFOPOWER) then
      ReadSelected(VI);
    if ContainsText(FObjects[VI].ClassName, 'DBGrid') then
      ReadColumnItems(VI);
    VField := FieldOf(VI);
    if VField = '' then
      Continue;
    VText := OwnCaption(VI);
    if EndsWithOne(FObjects[VI].ClassName, COLUMN_SUFFIXES) then
      Add(cskGrid, VI, VField, VText)
    else if Trim(VText) <> '' then
      Add(cskControl, VI, VField, VText)
    else
      VOpen := VOpen + [VI];
  end;
  { FocusControl and layout items first, then the row, then above: a label is used once. }
  VRest := nil;
  for VI in VOpen do
  begin
    if not FLayouts.TryGetValue(LowerCase(FObjects[VI].Name), VText) then
      VText := '';
    if (VText <> '') or not FFocus.TryGetValue(LowerCase(FObjects[VI].Name), VLabel) then
      VLabel := NONE;
    if VText <> '' then
      Add(cskLayout, VI, FieldOf(VI), VText)
    else if VLabel <> NONE then
    begin
      FTaken[VLabel] := True;
      Add(cskLabel, VI, FieldOf(VI), FProp(VLabel, 'Caption'));
    end
    else if FBoxes[VI].HasPlace then
      VRest := VRest + [VI];
  end;
  VOpen := nil;
  for VI in VRest do
  begin
    VLabel := LabelLeftOf(VI);
    if VLabel = NONE then
      VOpen := VOpen + [VI]
    else
    begin
      FTaken[VLabel] := True;
      Add(cskLabel, VI, FieldOf(VI), FProp(VLabel, 'Caption'));
    end;
  end;
  for VI in VOpen do
  begin
    VLabel := LabelAbove(VI);
    if VLabel = NONE then
      Continue;
    FTaken[VLabel] := True;
    Add(cskLabel, VI, FieldOf(VI), FProp(VLabel, 'Caption'));
  end;
  Result := FResult;
end;

function ReadCaptionSources(const pObjects: TArray<TDfmObjectRow>; const pProps: TArray<TDfmPropertyRow>;
  const pProp: TCaptionPropFunc): TArray<TCaptionSource>;
var
  VReader: TReader;
begin
  VReader := TReader.Create(pObjects, pProps, pProp);
  try
    Result := VReader.Run;
  finally
    VReader.Free;
  end;
end;

{ ---- the unit ---- }

function LineAt(const pText: string; pIndex: Integer): Integer;
var
  VI: Integer;
begin
  Result := 1;
  for VI := 1 to Min(pIndex, Length(pText)) do
    if pText[VI] = #10 then
      Inc(Result);
end;

{ The text of one string literal; '' = anything else (an expression, two literals). }
function LiteralText(const pText: string): string;
const
  QUOTE = '''';
var
  VText: string;
begin
  VText := Trim(pText);
  if not TRegEx.IsMatch(VText, '^''(?:[^'']|'''')*''$') then
    Exit('');
  Result := VText.Substring(1, VText.Length - 2).Replace(QUOTE + QUOTE, QUOTE);
end;

{ The field a name before .DisplayLabel stands for: a component, or the FieldByName call of a dataset. }
function CodeTarget(const pMatch: TMatch; const pUnitText: string; out pSource: TCaptionSource): Boolean;
var
  VArg: TGroup;
begin
  pSource := Default(TCaptionSource);
  pSource.Kind := cskCode;
  VArg := pMatch.Groups[GROUP_ARGUMENT];
  if not VArg.Success then
    pSource.FieldComponent := pMatch.Groups[GROUP_NAME].Value
  else
  begin
    pSource.DataSet := pMatch.Groups[GROUP_NAME].Value;
    pSource.FieldName := LiteralText(pUnitText.Substring(VArg.Index - 1, VArg.Length));
  end;
  pSource.Component := pMatch.Groups[GROUP_NAME].Value;
  Result := (pSource.FieldComponent <> '') or (pSource.FieldName <> '');
end;

function ReadCodeCaptions(const pUnitText: string): TArray<TCaptionSource>;
var
  VCode, VKey: string;
  VMatch: TMatch;
  VValue: TGroup;
  VSource, VKnown: TCaptionSource;
  VSeen: TDictionary<string, TCaptionSource>;
  VOrder: TArray<string>;
begin
  Result := nil;
  if not ContainsText(pUnitText, 'DisplayLabel') then
    Exit;
  VCode := ScanPascal(pUnitText).Code;
  VOrder := nil;
  VSeen := TDictionary<string, TCaptionSource>.Create;
  try
    for VMatch in TRegEx.Matches(VCode, PAT_LABEL, [roIgnoreCase]) do
    begin
      if not CodeTarget(VMatch, pUnitText, VSource) then
        Continue;
      VValue := VMatch.Groups[GROUP_VALUE];
      VSource.Caption := CleanCaption(LiteralText(pUnitText.Substring(VValue.Index - 1, VValue.Length)));
      VSource.Line := LineAt(pUnitText, VMatch.Groups[GROUP_NAME].Index);
      VKey := LowerCase(VSource.Component + '|' + VSource.FieldName);
      if not VSeen.TryGetValue(VKey, VKnown) then
      begin
        VOrder := VOrder + [VKey];
        VSeen.Add(VKey, VSource);
      end
      else if VKnown.Caption <> VSource.Caption then
      begin
        VKnown.Caption := '';
        VSeen.AddOrSetValue(VKey, VKnown);
      end;
    end;
    for VKey in VOrder do
      if not IsPlaceholderCaption(VSeen[VKey].Caption) then
        Result := Result + [VSeen[VKey]];
  finally
    VSeen.Free;
  end;
end;

function DatasetsGivenTo(const pUnitText, pDataSource: string): TArray<string>;
var
  VMatch: TMatch;
  VName: string;
begin
  Result := nil;
  if (pDataSource = '') or not ContainsText(pUnitText, pDataSource) then
    Exit;
  for VMatch in TRegEx.Matches(ScanPascal(pUnitText).Code, Format(PAT_DATASET, [TRegEx.Escape(pDataSource)]), [roIgnoreCase]) do
  begin
    VName := VMatch.Groups[GROUP_NAME].Value.Replace(' ', '');
    if StartsText('Self.', VName) then
      VName := VName.Substring(Length('Self.'));
    if not MatchText(VName, Result + ['nil']) then
      Result := Result + [VName];
  end;
end;

end.
