unit DragLint.Plugin.GridPropDiff.Model;

{ drag-lint 1.62 lane GRIDPROP: the GUI-free model behind the Write to Grid diff dialog (DragLint.Plugin.GridPropDiff.Form).
  It reads the plan JSON of `repo write-grid --columns ... --json` (frozen in lanes\v162\GRIDPROP\REPORT-0.md section 2:
  changeSet, notes, selection, propertyChanges, dfmText), keeps ONE tick state for every change (inserts open ticked,
  property rows open unticked, blocked rows never ticked; a tick follows `requires`), composes the DFM text after the
  ticked hunks (no engine run per tick) and writes the --select file text. Tests: tests\plugin\gridprop
  (GridPropDiffModelTests.dpr: the composed text equals the bytes ApplyGridWrite writes -- P10). }

interface

uses
  System.SysUtils;

type
  /// <summary>Raised when the text is not a write-grid plan JSON object.</summary>
  EGridPropDiffError = class(Exception);

  /// <summary>One change of the plan: a new column (insert) or a property row of a selected column.</summary>
  /// <remarks>A value type.</remarks>
  TGpdRow = record
    /// <summary>Change id.</summary>
    Id: Integer;
    /// <summary>True for a property row (`propertyChanges`), False for a new column.</summary>
    IsProperty: Boolean;
    /// <summary>The column (component name, `Columns[i]`, or the new column's name) and its field.</summary>
    Column: string;
    Field: string;
    /// <summary>The DFM property; '' for a new column.</summary>
    PropertyName: string;
    /// <summary>insert, update or delete.</summary>
    Op: string;
    /// <summary>The DFM value and the repository value ('' = not stated).</summary>
    Current: string;
    Repository: string;
    /// <summary>The repository cell (TABLE.COLUMN) of a property row.</summary>
    Source: string;
    /// <summary>`editor:COLUMN` for an editor row; ''.</summary>
    Group: string;
    /// <summary>Ids that must be ticked with this one.</summary>
    Requires: TArray<Integer>;
    /// <summary>Why it can never be applied ('' = it can) and what the user should know.</summary>
    Blocked: string;
    Note: string;
  end;

  /// <summary>One hunk of an object's text: lines From..LineTo of Before (0-based, inclusive) become Lines; LineTo =
  /// From - 1 inserts before line From.</summary>
  TGpdHunk = record
    Id: Integer;
    From: Integer;
    LineTo: Integer;
    Lines: TArray<string>;
  end;

  /// <summary>The text of one DFM object the plan changes.</summary>
  TGpdText = record
    ObjectName: string;
    ObjClass: string;
    Before: TArray<string>;
    Hunks: TArray<TGpdHunk>;
  end;

  /// <summary>The plan and the tick state of the dialog.</summary>
  /// <remarks>Not thread-safe; the dialog owns one instance.</remarks>
  TGridPropDiffModel = class
  strict private
    FPlanId: string;
    FView: string;
    FSelection: TArray<string>;
    FRows: TArray<TGpdRow>;
    FTicked: TArray<Boolean>;
    FTexts: TArray<TGpdText>;
    function IndexOf(pId: Integer): Integer;
    procedure Tick(pIndex: Integer; var pSeen: TArray<Boolean>);
    procedure Untick(pIndex: Integer; var pSeen: TArray<Boolean>);
  public
    /// <summary>Reads a plan.</summary>
    /// <param name="pJson">The output of `repo write-grid ... --json`; text before the first `{` is ignored.</param>
    /// <exception cref="EGridPropDiffError">No JSON object, or not a write-grid plan.</exception>
    constructor Create(const pJson: string);
    /// <summary>Is the change ticked?</summary>
    /// <param name="pId">Change id.</param>
    /// <returns>False for an unknown id.</returns>
    function Ticked(pId: Integer): Boolean;
    /// <summary>Ticks or unticks a change. Ticking also ticks every change it requires; unticking also unticks every
    /// change that requires it (both transitively). A blocked change is never ticked.</summary>
    /// <param name="pId">Change id; an unknown id does nothing.</param>
    /// <param name="pValue">The new state.</param>
    procedure SetTicked(pId: Integer; pValue: Boolean);
    /// <summary>Ticks or unticks the given changes (with their requires, as SetTicked).</summary>
    /// <param name="pIds">Change ids.</param>
    /// <param name="pValue">The new state.</param>
    procedure SetAllTicked(const pIds: TArray<Integer>; pValue: Boolean);
    /// <summary>The ticked change ids, in id order.</summary>
    /// <returns>The ids.</returns>
    function TickedIds: TArray<Integer>;
    /// <summary>The ids of the rows of one column page: a selected column's property rows, or (pColumn = '') the new
    /// columns.</summary>
    /// <param name="pColumn">A name of Selection, or ''.</param>
    /// <returns>The ids in id order.</returns>
    function IdsOfColumn(const pColumn: string): TArray<Integer>;
    /// <summary>The lines of one object after its ticked hunks.</summary>
    /// <param name="pText">Index in Texts.</param>
    /// <returns>Before with the ticked hunks applied in From order (at one insertion point in id order).</returns>
    function AfterLines(pText: Integer): TArray<string>;
    /// <summary>The --select file for the ticked changes.</summary>
    /// <returns>`# plan ID` and one id per line (CRLF); '' when nothing is ticked.</returns>
    function SelectFileText: string;
    /// <summary>The plan id, the view and the selected columns.</summary>
    property PlanId: string read FPlanId;
    property View: string read FView;
    property Selection: TArray<string> read FSelection;
    /// <summary>Every change in id order.</summary>
    property Rows: TArray<TGpdRow> read FRows;
    /// <summary>The objects the plan changes.</summary>
    property Texts: TArray<TGpdText> read FTexts;
  end;

/// <summary>Applies hunks to the lines of an object.</summary>
/// <param name="pBefore">The lines as the DFM has them.</param>
/// <param name="pHunks">The hunks to apply; they never overlap.</param>
/// <returns>The lines after: in From order, an insertion before a replacement at the same line, else id order.</returns>
function ComposeGpdHunks(const pBefore: TArray<string>; const pHunks: TArray<TGpdHunk>): TArray<string>;

implementation

uses
  System.Generics.Collections,
  System.Math,
  System.JSON;

const
  CRLF = #13#10;
  PLAN_MARK = '# plan ';
  VERB_WRITE_GRID = 'write-grid';

function StrOf(pObject: TJSONObject; const pName: string): string;
begin
  if (pObject = nil) or not pObject.TryGetValue<string>(pName, Result) then
    Result := '';
end;

function IntOf(pObject: TJSONObject; const pName: string): Integer;
begin
  if (pObject = nil) or not pObject.TryGetValue<Integer>(pName, Result) then
    Result := 0;
end;

function ArrOf(pObject: TJSONObject; const pName: string): TJSONArray;
begin
  if (pObject = nil) or not pObject.TryGetValue<TJSONArray>(pName, Result) then
    Result := nil;
end;

function LinesOf(pArray: TJSONArray): TArray<string>;
var
  VI: Integer;
begin
  Result := nil;
  if pArray <> nil then
    for VI := 0 to pArray.Count - 1 do
      Result := Result + [pArray.Items[VI].Value];
end;

function ComposeGpdHunks(const pBefore: TArray<string>; const pHunks: TArray<TGpdHunk>): TArray<string>;
var
  VSorted: TArray<TGpdHunk>;
  VHunk: TGpdHunk;
  VI, VAt: Integer;

  function Precedes(const pA, pB: TGpdHunk): Boolean;
  begin
    if pA.From <> pB.From then
      Exit(pA.From < pB.From);
    if (pA.LineTo < pA.From) <> (pB.LineTo < pB.From) then
      Exit(pA.LineTo < pA.From);
    Result := pA.Id < pB.Id;
  end;

begin
  VSorted := nil;
  for VHunk in pHunks do
  begin
    VI := Length(VSorted);
    while (VI > 0) and Precedes(VHunk, VSorted[VI - 1]) do
      Dec(VI);
    Insert(VHunk, VSorted, VI);
  end;
  Result := nil;
  VAt := 0;
  for VHunk in VSorted do
  begin
    while (VAt < VHunk.From) and (VAt < Length(pBefore)) do
    begin
      Result := Result + [pBefore[VAt]];
      Inc(VAt);
    end;
    Result := Result + VHunk.Lines; // dl:ok concat-in-loop@1d2b -- REVIEWED v162 GRIDPROP: TArray<string> + TArray<string>, an array append, not a string build (rule reads the element type as the result type)
    if VHunk.LineTo + 1 > VAt then
      VAt := VHunk.LineTo + 1;
  end;
  while VAt < Length(pBefore) do
  begin
    Result := Result + [pBefore[VAt]];
    Inc(VAt);
  end;
end;

{ TGridPropDiffModel }

constructor TGridPropDiffModel.Create(const pJson: string);
var
  VValue: TJSONValue;
  VRoot, VItem, VHunkItem: TJSONObject;
  VChanges, VNotes, VProps, VTexts, VHunks, VIds: TJSONArray;
  VI, VJ, VAt: Integer;
  VRow: TGpdRow;
  VText: TGpdText;
  VHunk: TGpdHunk;
  VTarget: string;
begin
  inherited Create;
  VAt := pJson.IndexOf('{');
  VValue := if VAt < 0 then nil else TJSONObject.ParseJSONValue(pJson.Substring(VAt));
  try
    if VValue is not TJSONObject then
      raise EGridPropDiffError.Create('no plan: the engine printed no JSON object');
    VRoot := TJSONObject(VValue);
    if StrOf(VRoot, 'verb') <> VERB_WRITE_GRID then
      raise EGridPropDiffError.Create('not a write-grid plan');
    FPlanId := StrOf(VRoot, 'plan');
    FView := StrOf(VRoot, 'view');
    FSelection := LinesOf(ArrOf(VRoot, 'selection'));
    VChanges := nil;
    if VRoot.GetValue('changeSet') is TJSONObject then
      VChanges := ArrOf(TJSONObject(VRoot.GetValue('changeSet')), 'changes');
    VNotes := ArrOf(VRoot, 'notes');
    VProps := ArrOf(VRoot, 'propertyChanges');
    if VChanges <> nil then
      for VI := 0 to VChanges.Count - 1 do
      begin
        VItem := VChanges.Items[VI] as TJSONObject;
        VRow := Default(TGpdRow);
        VRow.Id := IntOf(VItem, 'id');
        VRow.Op := StrOf(VItem, 'op');
        VTarget := StrOf(VItem, 'target');
        VRow.Column := VTarget.Substring(VTarget.IndexOf(' ') + 1);
        VRow.PropertyName := StrOf(VItem, 'prop');
        VRow.Current := StrOf(VItem, 'old');
        VRow.Repository := StrOf(VItem, 'new');
        VRow.Blocked := StrOf(VItem, 'blocked');
        if (VNotes <> nil) and (VI < VNotes.Count) then
          VRow.Note := VNotes.Items[VI].Value;
        FRows := FRows + [VRow];
        FTicked := FTicked + [(VRow.Blocked = '') and (VItem.GetValue('checked') is TJSONBool)
          and TJSONBool(VItem.GetValue('checked')).AsBoolean];
      end;
    if VProps <> nil then
      for VI := 0 to VProps.Count - 1 do
      begin
        VItem := VProps.Items[VI] as TJSONObject;
        VAt := IndexOf(IntOf(VItem, 'id'));
        if VAt < 0 then
          Continue;
        VRow := FRows[VAt];
        VRow.IsProperty := True;
        VRow.Column := StrOf(VItem, 'column');
        VRow.Field := StrOf(VItem, 'field');
        VRow.PropertyName := StrOf(VItem, 'property');
        VRow.Op := StrOf(VItem, 'op');
        VRow.Current := StrOf(VItem, 'current');
        VRow.Repository := StrOf(VItem, 'repository');
        VRow.Source := StrOf(VItem, 'source');
        VRow.Group := StrOf(VItem, 'group');
        VRow.Blocked := StrOf(VItem, 'blocked');
        VRow.Note := StrOf(VItem, 'note');
        VIds := ArrOf(VItem, 'requires');
        VRow.Requires := nil;
        if VIds <> nil then
          for VJ := 0 to VIds.Count - 1 do
            VRow.Requires := VRow.Requires + [VIds.Items[VJ].AsType<Integer>];
        FRows[VAt] := VRow;
        FTicked[VAt] := False;
      end;
    VTexts := ArrOf(VRoot, 'dfmText');
    if VTexts <> nil then
      for VI := 0 to VTexts.Count - 1 do
      begin
        VItem := VTexts.Items[VI] as TJSONObject;
        VText := Default(TGpdText);
        VText.ObjectName := StrOf(VItem, 'object');
        VText.ObjClass := StrOf(VItem, 'class');
        VText.Before := LinesOf(ArrOf(VItem, 'before'));
        VHunks := ArrOf(VItem, 'hunks');
        if VHunks <> nil then
          for VJ := 0 to VHunks.Count - 1 do
          begin
            VHunkItem := VHunks.Items[VJ] as TJSONObject;
            VHunk.Id := IntOf(VHunkItem, 'id');
            VHunk.From := IntOf(VHunkItem, 'from');
            VHunk.LineTo := IntOf(VHunkItem, 'to');
            VHunk.Lines := LinesOf(ArrOf(VHunkItem, 'lines'));
            VText.Hunks := VText.Hunks + [VHunk];
          end;
        FTexts := FTexts + [VText];
      end;
  finally
    VValue.Free;
  end;
end;

function TGridPropDiffModel.IndexOf(pId: Integer): Integer;
begin
  for Result := 0 to High(FRows) do
    if FRows[Result].Id = pId then
      Exit;
  Result := -1;
end;

function TGridPropDiffModel.Ticked(pId: Integer): Boolean;
var
  VAt: Integer;
begin
  VAt := IndexOf(pId);
  Result := (VAt >= 0) and FTicked[VAt];
end;

procedure TGridPropDiffModel.Tick(pIndex: Integer; var pSeen: TArray<Boolean>);
var
  VId, VAt: Integer;
begin
  if not InRange(pIndex, 0, High(FRows)) or not InRange(pIndex, 0, High(pSeen)) or not InRange(pIndex, 0, High(FTicked))
    or pSeen[pIndex] or (FRows[pIndex].Blocked <> '') then
    Exit;
  pSeen[pIndex] := True;
  FTicked[pIndex] := True;
  for VId in FRows[pIndex].Requires do
  begin
    VAt := IndexOf(VId);
    if VAt >= 0 then
      Tick(VAt, pSeen);
  end;
end;

procedure TGridPropDiffModel.Untick(pIndex: Integer; var pSeen: TArray<Boolean>);
var
  VI, VId: Integer;
begin
  if not InRange(pIndex, 0, High(FRows)) or not InRange(pIndex, 0, High(pSeen)) or not InRange(pIndex, 0, High(FTicked))
    or pSeen[pIndex] then
    Exit;
  pSeen[pIndex] := True;
  FTicked[pIndex] := False;
  for VI := 0 to High(FRows) do
    for VId in FRows[VI].Requires do
      if VId = FRows[pIndex].Id then
        Untick(VI, pSeen);
end;

procedure TGridPropDiffModel.SetTicked(pId: Integer; pValue: Boolean);
var
  VAt: Integer;
  VSeen: TArray<Boolean>;
begin
  VAt := IndexOf(pId);
  if VAt < 0 then
    Exit;
  SetLength(VSeen, Length(FRows));
  if pValue then
    Tick(VAt, VSeen)
  else
    Untick(VAt, VSeen);
end;

procedure TGridPropDiffModel.SetAllTicked(const pIds: TArray<Integer>; pValue: Boolean);
var
  VId: Integer;
begin
  for VId in pIds do
    SetTicked(VId, pValue);
end;

function TGridPropDiffModel.TickedIds: TArray<Integer>;
var
  VI: Integer;
begin
  Result := nil;
  for VI := 0 to High(FRows) do
    if FTicked[VI] then
      Result := Result + [FRows[VI].Id];
end;

function TGridPropDiffModel.IdsOfColumn(const pColumn: string): TArray<Integer>;
var
  VRow: TGpdRow;
begin
  Result := nil;
  for VRow in FRows do
    if (pColumn = '') and not VRow.IsProperty then
      Result := Result + [VRow.Id]
    else if (pColumn <> '') and VRow.IsProperty and SameText(VRow.Column, pColumn) then
      Result := Result + [VRow.Id];
end;

function TGridPropDiffModel.AfterLines(pText: Integer): TArray<string>;
var
  VHunk: TGpdHunk;
  VChosen: TArray<TGpdHunk>;
begin
  if (pText < 0) or (pText > High(FTexts)) then
    Exit(nil);
  VChosen := nil;
  for VHunk in FTexts[pText].Hunks do
    if Ticked(VHunk.Id) then
      VChosen := VChosen + [VHunk];
  Result := ComposeGpdHunks(FTexts[pText].Before, VChosen);
end;

function TGridPropDiffModel.SelectFileText: string;
var
  VId: Integer;
  VLines: TArray<string>;
begin
  if Length(TickedIds) = 0 then
    Exit('');
  VLines := [PLAN_MARK + FPlanId];
  for VId in TickedIds do
    VLines := VLines + [IntToStr(VId)];
  Result := string.Join(CRLF, VLines) + CRLF;
end;

end.
