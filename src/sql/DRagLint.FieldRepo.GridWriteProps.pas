unit DRagLint.FieldRepo.GridWriteProps;

{ drag-lint 1.62 -- PLAN-162 row 18 (owner Q162-5 B extended): the property-row helpers of `repo write-grid --columns`:
  DFM value compare, editor entries, TDBGrid Columns items, recording the chosen rows in a document, plan hunks. Moved
  out of DRagLint.FieldRepo.GridWrite (GRIDPROP.1b) without a change of behaviour; the planner stays there. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.FieldRepo.GridWrite.Untangle;

const
  CRLF = #13#10;
  STEP = '  ';
  BYTE_LF = 10;
  BYTE_CR = 13;
  ITEM_OPEN_LINE = '^\s*<?\s*item\s*$';
  PROP_CAPTION = 'Caption';
  PROP_TITLE_CAPTION = 'Title.Caption';
  PROP_HEADER_HINT = 'HeaderHint';
  PROP_WIDTH = 'Width';
  PROP_COLUMNS = 'Columns';
  PROP_FIELD = 'FieldName';
  PROP_FIELD_NAME = 'DataBinding.FieldName';
  PROP_EDITOR_CLASS = 'PropertiesClassName';
  PROP_BAND_INDEX = 'Position.BandIndex';
  PROP_COL_INDEX = 'Position.ColIndex';
  PROP_ROW_INDEX = 'Position.RowIndex';

/// <summary>The text of bytes pFrom..pTo-1, one char per byte.</summary>
/// <param name="pBytes">The source bytes.</param>
/// <param name="pFrom">First byte, zero based.</param>
/// <param name="pTo">One past the last byte.</param>
/// <returns>The text.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridWrite.TGridWritePlanner.Raw (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.Seal (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWriteProps.BlockLines (DRagLint.FieldRepo.GridWriteProps.pas), DRagLint.FieldRepo.GridWriteProps.ColumnsLiteral (DRagLint.FieldRepo.GridWriteProps.pas)</para>
/// <para>Calls: Char</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BytesText(const pBytes: TBytes; pFrom, pTo: Integer): string;

/// <summary>The lines of an object block, from the start of its first line to its `end`.</summary>
/// <param name="pBytes">The DFM bytes.</param>
/// <param name="pStart">Start byte of the object.</param>
/// <param name="pFinish">End byte of the object.</param>
/// <returns>The lines, CR removed.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridWrite.TGridWritePlanner.ScratchLines (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.TextIndex (DRagLint.FieldRepo.GridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridWriteProps.BytesText, DRagLint.FieldRepo.GridWriteProps.TextLines</para>
/// <para>Returns: TextLines(BytesText(pBytes, VFrom, pFinish))</para>
/// <seealso cref="DRagLint.FieldRepo.GridWriteProps.BytesText"/>
/// <seealso cref="DRagLint.FieldRepo.GridWriteProps.TextLines"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function BlockLines(const pBytes: TBytes; pStart, pFinish: Integer): TArray<string>;

/// <summary>A DFM value as the user reads it: the string of a string literal, else the trimmed text.</summary>
/// <param name="pValue">The DFM value text.</param>
/// <returns>The shown value.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanEditorRows (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanPositionRows (DRagLint.FieldRepo.GridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmWrite.DfmLiteralText, System.SysUtils.Trim, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Returns: if pValue.StartsWith('''') or pValue.StartsWith('#') then DfmLiteralText(pValue)</para>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.DfmLiteralText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ShownValue(const pValue: string): string;

/// <summary>Section-3 compare: strings exact, integers numeric, identifiers / booleans / sets case-insensitive.</summary>
/// <param name="pA">First DFM value.</param>
/// <param name="pB">Second DFM value.</param>
/// <returns>True when they are the same value.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanEditorRows (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanPositionRows (DRagLint.FieldRepo.GridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmWrite.DfmLiteralText, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.TryStrToInt64, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.Replace/2, System.SysUtils.TStringHelper.StartsWith/1</para>
/// <para>Returns: pA = pB; DfmLiteralText(pA) = DfmLiteralText(pB); VA = VB; SameText(pA.Replace(' ', ''), pB.Replace(' ', ''))</para>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.DfmLiteralText"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TryStrToInt64"/>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SameDfmValue(const pA, pB: string): Boolean;

/// <summary>The `Properties.X = value` entries of an editor text, each with its continuation lines.</summary>
/// <param name="pText">The editor text.</param>
/// <returns>The entries.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanEditorRows (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWriteProps.ComposeEditor (DRagLint.FieldRepo.GridWriteProps.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmWrite.DfmEditorText, DRagLint.FieldRepo.GridWriteProps.TextLines</para>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.DfmEditorText"/>
/// <seealso cref="DRagLint.FieldRepo.GridWriteProps.TextLines"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EditorEntries(const pText: string): TArray<string>;

/// <summary>The property name of an editor entry.</summary>
/// <param name="pEntry">An entry of EditorEntries.</param>
/// <returns>The text before the first '=', trimmed.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanEditorRows (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanPositionRows (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWriteProps.EntryIndex (DRagLint.FieldRepo.GridWriteProps.pas)</para>
/// <para>Calls: Copy, Pos, System.SysUtils.Trim</para>
/// <para>Returns: Trim(Copy(pEntry, 1, Pos('=', pEntry) - 1))</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EntryKey(const pEntry: string): string;

/// <summary>The value of an editor entry.</summary>
/// <param name="pEntry">An entry of EditorEntries.</param>
/// <returns>The text after the first '=', trimmed.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanEditorRows (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanPositionRows (DRagLint.FieldRepo.GridWrite.pas)</para>
/// <para>Calls: Copy, Pos, System.SysUtils.Trim</para>
/// <para>Returns: Trim(Copy(pEntry, Pos('=', pEntry) + 1, MaxInt))</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EntryValue(const pEntry: string): string;

/// <summary>The index of the entry named pKey.</summary>
/// <param name="pEntries">The entries.</param>
/// <param name="pKey">The property name; compared case-insensitively.</param>
/// <returns>The zero-based index, -1 = none.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanEditorRows (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanPositionRows (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWriteProps.ComposeEditor (DRagLint.FieldRepo.GridWriteProps.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridWriteProps.EntryKey, System.SysUtils.SameText/2</para>
/// <para>Returns: 0 to High(pEntries) do; -1</para>
/// <seealso cref="DRagLint.FieldRepo.GridWriteProps.EntryKey"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function EntryIndex(const pEntries: TArray<string>; const pKey: string): Integer;

/// <summary>The value of a TDBGrid's Columns, as SetProp takes it: the old items byte for byte except the chosen
/// property rows, then the new items.</summary>
/// <param name="pBytes">The DFM bytes.</param>
/// <param name="pDoc">The parsed document.</param>
/// <param name="pGrid">The grid object index.</param>
/// <param name="pProp">The collection property name.</param>
/// <param name="pEdits">The chosen property rows of the grid's items.</param>
/// <param name="pItems">The new items.</param>
/// <returns>The literal, for SetProp with pByteText: the old items keep their bytes and numbers, new letters are in the notation of the form.</returns>
/// <exception cref="EDfmWriteError">An edited item does not exist, or the code page of an old form does not have a letter.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridWrite.AddPlacementObjects (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWriteProps.RecordPropEdits (DRagLint.FieldRepo.GridWriteProps.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridWriteProps.BytesText, DRagLint.FieldRepo.GridWriteProps.EditGridItem, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Join/2, System.SysUtils.TStringHelper.Split/1, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.Substring/1, System.SysUtils.TStringHelper.Substring/2</para>
/// <seealso cref="DRagLint.FieldRepo.GridWriteProps.BytesText"/>
/// <seealso cref="DRagLint.FieldRepo.GridWriteProps.EditGridItem"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.TStringHelper.Join"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ColumnsLiteral(const pBytes: TBytes; pDoc: TDfmDocument; pGrid: Integer; const pProp: string;
  const pEdits: TArray<TGridWritePropRow>; const pItems: TArray<string>): string;

/// <summary>Records the chosen property rows in a document: TDBGrid rows (and the new items) as one Columns value;
/// cxGrid rows per column, the rows of an editor group as one SetEditor.</summary>
/// <param name="pDoc">The document to edit.</param>
/// <param name="pBytes">Its bytes.</param>
/// <param name="pView">The view object index.</param>
/// <param name="pDbGrid">True for a TDBGrid.</param>
/// <param name="pRows">The chosen property rows.</param>
/// <param name="pNewItems">New Columns items (TDBGrid).</param>
/// <exception cref="EDfmWriteError">A named column does not exist.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridWrite.ApplyGridWrite (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.ScratchLines (DRagLint.FieldRepo.GridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmDocument.FindObject, DRagLint.FieldRepo.DfmWrite.TDfmDocument.RemoveProp, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetEditor, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetProp, DRagLint.FieldRepo.DfmWrite.TDfmDocument.TryEditor, DRagLint.FieldRepo.GridWriteProps.ColumnsLiteral, DRagLint.FieldRepo.GridWriteProps.ComposeEditor, DRagLint.FieldRepo.GridWriteProps.CxPropOrder, System.StrUtils.MatchText, System.SysUtils.Exception.Create/1, System.SysUtils.SameText/2</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 42 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.FindObject"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.RemoveProp"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetEditor"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetProp"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.TryEditor"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RecordPropEdits(pDoc: TDfmDocument; const pBytes: TBytes; pView: Integer; pDbGrid: Boolean;
  const pRows: TArray<TGridWritePropRow>; const pNewItems: TArray<string>);

/// <summary>Equal line lists.</summary>
/// <param name="pA">First list.</param>
/// <param name="pB">Second list.</param>
/// <returns>True when equal.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridWrite.TGridWritePlanner.CheckPropRows (DRagLint.FieldRepo.GridWrite.pas)</para>
/// <para>Returns: False; True</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SameLines(const pA, pB: TArray<string>): Boolean;

/// <summary>The hunk turning pBefore into pAfter (common head and tail kept).</summary>
/// <param name="pId">The change id the hunk carries.</param>
/// <param name="pBefore">The old lines.</param>
/// <param name="pAfter">The new lines.</param>
/// <param name="pHunk">The hunk.</param>
/// <returns>False when the lists are equal.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridWrite.TGridWritePlanner.CheckPropRows (DRagLint.FieldRepo.GridWrite.pas)</para>
/// <para>Calls: Copy, Default</para>
/// <para>Returns: (pHunk.LineTo &gt;= pHunk.From) or (Length(pHunk.Lines) &gt; 0)</para>
/// <para>Mutates: pHunk (out)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DiffHunk(pId: Integer; const pBefore, pAfter: TArray<string>; out pHunk: TGridWriteHunk): Boolean;

/// <summary>pBefore with the hunks applied: in From order, an insertion before a replacement at the same line, else
/// id order.</summary>
/// <param name="pBefore">The old lines.</param>
/// <param name="pHunks">The hunks.</param>
/// <returns>The new lines.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.GridWrite.TGridWritePlanner.CheckPropRows (DRagLint.FieldRepo.GridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.GridWriteProps.ComposeHunks.Before, Insert</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="DRagLint.FieldRepo.GridWriteProps.ComposeHunks.Before"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ComposeHunks(const pBefore: TArray<string>; const pHunks: TArray<TGridWriteHunk>): TArray<string>;

implementation

uses
  System.StrUtils,
  System.RegularExpressions,
  System.Math,
  DRagLint.FieldRepo.ChangeSet;

const
  ITEM_STEP = '    '; // a collection item below its object: the property line, then the item
  GRID_ITEM_ORDER: array[0..3] of string = ('Expanded', PROP_FIELD, PROP_TITLE_CAPTION, PROP_WIDTH);

function BytesText(const pBytes: TBytes; pFrom, pTo: Integer): string;
var
  VI: Integer;
begin
  SetLength(Result, pTo - pFrom);
  for VI := pFrom to pTo - 1 do
    Result[VI - pFrom + 1] := Char(pBytes[VI]);
end;

{ Where SetProp puts a property a column block does not state yet. }
function CxPropOrder: TArray<string>;
begin
  Result := [PROP_CAPTION, PROP_FIELD_NAME, PROP_EDITOR_CLASS, PROP_HEADER_HINT, PROP_WIDTH, PROP_BAND_INDEX, PROP_COL_INDEX, PROP_ROW_INDEX];
end;

{ The lines of a text, CR removed; none for ''. }
function TextLines(const pText: string): TArray<string>;
begin
  if pText = '' then
    Exit(nil);
  Result := pText.Replace(#13, '').Split([#10]);
end;

{ The lines of an object block, from the start of its first line to its `end`. }
function BlockLines(const pBytes: TBytes; pStart, pFinish: Integer): TArray<string>;
var
  VFrom: Integer;
begin
  VFrom := pStart;
  while (VFrom > 0) and (pBytes[VFrom - 1] not in [BYTE_LF, BYTE_CR]) do
    Dec(VFrom);
  Result := TextLines(BytesText(pBytes, VFrom, pFinish));
end;

{ A DFM value as the user reads it: the string of a string literal, else the text. }
function ShownValue(const pValue: string): string;
begin
  Result := if pValue.StartsWith('''') or pValue.StartsWith('#') then DfmLiteralText(pValue) else Trim(pValue);
end;

{ Section-3 compare: strings exact, integers numeric, identifiers / booleans / sets case-insensitive. }
function SameDfmValue(const pA, pB: string): Boolean;
var
  VA, VB: Int64;
begin
  if pA.Contains(#10) or pB.Contains(#10) then
    Exit(pA = pB);
  if pA.StartsWith('''') or pA.StartsWith('#') or pB.StartsWith('''') or pB.StartsWith('#') then
    Exit(DfmLiteralText(pA) = DfmLiteralText(pB));
  if TryStrToInt64(Trim(pA), VA) and TryStrToInt64(Trim(pB), VB) then
    Exit(VA = VB);
  Result := SameText(pA.Replace(' ', ''), pB.Replace(' ', ''));
end;

{ The `Properties.X = value` entries of an editor text, each with its continuation lines. }
function EditorEntries(const pText: string): TArray<string>;
var
  VLine: string;
begin
  Result := nil;
  for VLine in TextLines(DfmEditorText(pText)) do
    if ((VLine <> '') and (VLine[1] > ' ')) or (Length(Result) = 0) then
      Result := Result + [VLine]
    else
      Result[High(Result)] := Result[High(Result)] + CRLF + VLine;
end;

function EntryKey(const pEntry: string): string;
begin
  Result := Trim(Copy(pEntry, 1, Pos('=', pEntry) - 1));
end;

function EntryValue(const pEntry: string): string;
begin
  Result := Trim(Copy(pEntry, Pos('=', pEntry) + 1, MaxInt));
end;

function EntryIndex(const pEntries: TArray<string>; const pKey: string): Integer;
begin
  for Result := 0 to High(pEntries) do
    if SameText(EntryKey(pEntries[Result]), pKey) then
      Exit;
  Result := -1;
end;

{ The editor of a column after the chosen rows of its editor group: a class row replaces the whole editor (its line rows
  then add the new lines); a line row updates, appends or removes one entry. }
procedure ComposeEditor(const pClass, pText: string; const pRows: TArray<TGridWritePropRow>; out pNewClass,
  pNewText: string);
var
  VEntries: TArray<string>;
  VRow: TGridWritePropRow;
  VAt: Integer;
begin
  pNewClass := pClass;
  VEntries := EditorEntries(pText);
  for VRow in pRows do
    if SameText(VRow.PropertyName, PROP_EDITOR_CLASS) then
    begin
      pNewClass := if VRow.Op = fcoDelete then '' else VRow.Repository;
      VEntries := nil;
    end;
  for VRow in pRows do
    if not SameText(VRow.PropertyName, PROP_EDITOR_CLASS) then
    begin
      VAt := EntryIndex(VEntries, VRow.PropertyName);
      if VRow.Op = fcoDelete then
      begin
        if VAt >= 0 then
          Delete(VEntries, VAt, 1);
      end
      else if VAt >= 0 then
        VEntries[VAt] := VRow.Literal
      else
        VEntries := VEntries + [VRow.Literal];
    end;
  pNewText := string.Join(CRLF, VEntries);
end;

function IndentOf(const pLine: string): Integer;
begin
  Result := 0;
  while (Result < Length(pLine)) and (pLine[Result + 1] = ' ') do
    Inc(Result);
end;

{ The line of property pName in lines pFirst..pLast (one level below the item line), -1 = none. }
function ItemPropLine(const pLines: TArray<string>; pFirst, pLast: Integer; const pName: string): Integer;
begin
  for Result := pFirst to pLast do
    if TRegEx.IsMatch(pLines[Result], '^\s*' + TRegEx.Escape(pName) + '\s*=', [roIgnoreCase]) then
      Exit;
  Result := -1;
end;

{ The lines pAt and its continuation lines (indented deeper). }
function PropLineCount(const pLines: TArray<string>; pAt, pLast: Integer): Integer;
begin
  if (pAt < 0) or (pAt > High(pLines)) then
    Exit(0);
  Result := 1;
  var Indent := IndentOf(pLines[pAt]);
  while (pAt + Result <= pLast) and (IndentOf(pLines[pAt + Result]) > Indent) do
    Inc(Result);
end;

{ One TDBGrid property row applied to the lines of the Columns value (item lines, the closing `>` removed). }
procedure EditGridItem(var pLines: TArray<string>; const pRow: TGridWritePropRow);
var
  VI, VItem, VFirst, VLast, VAt, VRank, VOther, VIndent: Integer;
  VLiteral: string;
begin
  VItem := -1;
  VFirst := -1;
  VLast := -1;
  for VI := 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[VI], ITEM_OPEN_LINE, [roIgnoreCase]) then
    begin
      Inc(VItem);
      if VItem = pRow.ItemIndex then
        VFirst := VI;
    end
    else if (VFirst >= 0) and (VLast < 0) and (IndentOf(pLines[VI]) = IndentOf(pLines[VFirst]))
      and TRegEx.IsMatch(pLines[VI], '^\s*end>?\s*$', [roIgnoreCase]) then
      VLast := VI;
  if (VFirst < 0) or (VLast < 0) or (VFirst > High(pLines)) or (VLast > High(pLines)) then
    raise EDfmWriteError.CreateFmt('%s has no item %d', [PROP_COLUMNS, pRow.ItemIndex]);
  VLiteral := if pRow.Literal.StartsWith(' ') then pRow.Literal else ' ' + pRow.Literal;
  VAt := ItemPropLine(pLines, VFirst + 1, VLast - 1, pRow.PropertyName);
  if InRange(VAt, 0, High(pLines)) then
  begin
    VIndent := IndentOf(pLines[VAt]);
    Delete(pLines, VAt, PropLineCount(pLines, VAt, VLast - 1));
    if pRow.Op <> fcoDelete then
      Insert(StringOfChar(' ', VIndent) + pRow.PropertyName + ' =' + VLiteral, pLines, VAt);
    Exit;
  end;
  if pRow.Op = fcoDelete then
    Exit;
  VRank := IndexText(pRow.PropertyName, GRID_ITEM_ORDER);
  VAt := VFirst + 1;
  for VI := VFirst + 1 to VLast - 1 do
  begin
    VOther := IndexText(Trim(Copy(pLines[VI], 1, Pos('=', pLines[VI]) - 1)), GRID_ITEM_ORDER);
    if (IndentOf(pLines[VI]) = IndentOf(pLines[VFirst]) + Length(STEP)) and (VOther >= 0) and (VOther <= VRank) then
      VAt := VI + PropLineCount(pLines, VI, VLast - 1);
  end;
  Insert(StringOfChar(' ', IndentOf(pLines[VFirst]) + Length(STEP)) + pRow.PropertyName + ' =' + VLiteral, pLines, VAt);
end;

{ The value of a TDBGrid's Columns, as SetProp takes it: the old items byte for byte except the chosen property rows,
  then the new items. }
function ColumnsLiteral(const pBytes: TBytes; pDoc: TDfmDocument; pGrid: Integer; const pProp: string;
  const pEdits: TArray<TGridWritePropRow>; const pItems: TArray<string>): string;
var
  VProp: TDfmwProp;
  VIndent, VLine: string;
  VStart: Integer;
  VLines: TArray<string>;
  VEdit: TGridWritePropRow;
begin
  VStart := pDoc.Objects[pGrid].Start;
  while (VStart > 0) and (pBytes[VStart - 1] not in [BYTE_LF, BYTE_CR]) do
    Dec(VStart);
  VIndent := BytesText(pBytes, VStart, pDoc.Objects[pGrid].Start);
  VLines := ['<'];
  for VProp in pDoc.Objects[pGrid].Props do
    if SameText(VProp.Name, pProp) then
    begin
      VLines := nil;
      for VLine in BytesText(pBytes, VProp.ValueStart, VProp.ValueEnd).Split([#10]) do
        VLines := VLines + [(if (VLines <> nil) and VLine.StartsWith(VIndent) then VLine.Substring(Length(VIndent))
          else VLine).TrimRight([#13])];
      VLines[High(VLines)] := VLines[High(VLines)].Substring(0, Length(VLines[High(VLines)]) - 1); // the closing '>'
    end;
  for VEdit in pEdits do
  begin
    var VInNotation: TGridWritePropRow := VEdit;
    VInNotation.Literal := pDoc.NewText(VEdit.Literal);
    EditGridItem(VLines, VInNotation);
  end;
  Result := string.Join(CRLF, VLines);
  { as a whole: a value can go over several lines }
  if pItems <> nil then Result := Result + pDoc.NewText(CRLF + ITEM_STEP + string.Join(CRLF + ITEM_STEP, pItems));
  Result := Result + '>';
end;

{ Records the chosen property rows in a document: TDBGrid rows (and the new items) as one Columns value; cxGrid rows
  per column, the rows of an editor group as one SetEditor. }
procedure RecordPropEdits(pDoc: TDfmDocument; const pBytes: TBytes; pView: Integer; pDbGrid: Boolean;
  const pRows: TArray<TGridWritePropRow>; const pNewItems: TArray<string>);
var
  VNames: TArray<string>;
  VName, VClass, VText, VNewClass, VNewText: string;
  VRow: TGridWritePropRow;
  VEditor: TArray<TGridWritePropRow>;
  VObject: Integer;
begin
  if pDbGrid then
  begin
    if (Length(pRows) > 0) or (Length(pNewItems) > 0) then
      pDoc.SetProp(pView, PROP_COLUMNS, ColumnsLiteral(pBytes, pDoc, pView, PROP_COLUMNS, pRows, pNewItems), nil, True);
    Exit;
  end;
  VNames := nil;
  for VRow in pRows do
    if not MatchText(VRow.ObjectName, VNames) then
      VNames := VNames + [VRow.ObjectName];
  var VOrder: TArray<string> := CxPropOrder;
  for VName in VNames do
  begin
    VObject := pDoc.FindObject(VName, '');
    if VObject < 0 then
      raise EDfmWriteError.Create('no column ' + VName);
    VEditor := nil;
    for VRow in pRows do
      if not SameText(VRow.ObjectName, VName) then
        Continue
      else if VRow.Group <> '' then
        VEditor := VEditor + [VRow]
      else if VRow.Op = fcoDelete then
        pDoc.RemoveProp(VObject, VRow.PropertyName)
      else
        pDoc.SetProp(VObject, VRow.PropertyName, VRow.Literal, VOrder);
    if Length(VEditor) > 0 then
    begin
      pDoc.TryEditor(VObject, VClass, VText);
      ComposeEditor(VClass, VText, VEditor, VNewClass, VNewText);
      pDoc.SetEditor(VObject, VNewClass, VNewText);
    end;
  end;
end;

{ Equal line lists. }
function SameLines(const pA, pB: TArray<string>): Boolean;
var
  VI: Integer;
begin
  if Length(pA) <> Length(pB) then
    Exit(False);
  for VI := 0 to High(pA) do
    if pA[VI] <> pB[VI] then
      Exit(False);
  Result := True;
end;

{ The hunk turning pBefore into pAfter (common head and tail kept); False when they are equal. }
function DiffHunk(pId: Integer; const pBefore, pAfter: TArray<string>; out pHunk: TGridWriteHunk): Boolean;
var
  VHead, VTail: Integer;
begin
  VHead := 0;
  while (VHead < Length(pBefore)) and (VHead < Length(pAfter)) and (pBefore[VHead] = pAfter[VHead]) do
    Inc(VHead);
  VTail := 0;
  while (VTail < Length(pBefore) - VHead) and (VTail < Length(pAfter) - VHead)
    and (pBefore[High(pBefore) - VTail] = pAfter[High(pAfter) - VTail]) do
    Inc(VTail);
  pHunk := Default(TGridWriteHunk);
  pHunk.Id := pId;
  pHunk.From := VHead;
  pHunk.LineTo := Length(pBefore) - VTail - 1;
  pHunk.Lines := Copy(pAfter, VHead, Length(pAfter) - VTail - VHead);
  Result := (pHunk.LineTo >= pHunk.From) or (Length(pHunk.Lines) > 0);
end;

{ pBefore with the hunks applied: in From order, an insertion before a replacement at the same line, else id order. }
function ComposeHunks(const pBefore: TArray<string>; const pHunks: TArray<TGridWriteHunk>): TArray<string>;
var
  VSorted: TArray<TGridWriteHunk>;
  VHunk: TGridWriteHunk;
  VI, VAt: Integer;

  function Before(const pA, pB: TGridWriteHunk): Boolean;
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
    while (VI > 0) and Before(VHunk, VSorted[VI - 1]) do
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
    Result := Result + VHunk.Lines;
    if VHunk.LineTo + 1 > VAt then
      VAt := VHunk.LineTo + 1;
  end;
  while VAt < Length(pBefore) do
  begin
    Result := Result + [pBefore[VAt]];
    Inc(VAt);
  end;
end;

end.
