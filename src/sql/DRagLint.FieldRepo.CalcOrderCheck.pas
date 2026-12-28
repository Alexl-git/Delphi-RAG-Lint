unit DRagLint.FieldRepo.CalcOrderCheck;

(* drag-lint 1.70 -- lane TTSLICE2 (TABLETOOLS PLAN.md slice 3, INBOX tabletools-dfm R2 repository half): the order of a
  HAND-WRITTEN OnCalcFields handler against the calc dependencies the repository stores. A calc field whose CALC_BODY reads
  another field through a {{FIELD}} macro (repo check's dependency edges) must be assigned AFTER that field: OnCalcFields
  starts with every calculated field cleared, so an assignment that comes first computes from Null. The lint rule
  calc-field-read-before-calculated sees a read in the handler's own text; this check sees the dependency the repository
  states, also when the handler does not spell the read out (it calls a routine, reads a local copy, ...).

  Pure text work: the DFM names the dataset's OnCalcFields handler and its persistent fields; the unit beside it holds the
  handler. Code inside a DLFR region (`repo gen-calc` writes the calc code there, in dependency order) is DL's and not
  checked; comments are blanked. A calc field is out of order when its LAST assignment comes before the FIRST assignment
  of a field it reads (so a default set early and overwritten after the input is fine). An assignment is `Comp.AsX / .Value / .Text :=` or
  `DS.FieldByName('F').AsX :=` (DS = the dataset or DataSet). *)

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>One read of a calculated field that a hand-written OnCalcFields handler makes before it assigns the field.</summary>
  TFrEarlyCalcRead = record
    /// <summary>The dataset component.</summary>
    Dataset: string;
    /// <summary>FieldName of the field read too early.</summary>
    Field: string;
    /// <summary>1-based unit line of the read.</summary>
    Line: Integer;
  end;

  /// <summary>Finds the early reads of one unit (its DFM is beside it). The caller of CheckRepository gives it: the engine passes
  /// the scan of the lint rule calc-field-read-before-calculated, so this layer does not depend on the lint units.</summary>
  TFrCalcReadScan = reference to function(const pUnitFile: string): TArray<TFrEarlyCalcRead>;

  /// <summary>One dataset of a DFM whose OnCalcFields is assigned.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.CalcOrderCheck.pas) ?, DRagLint.FieldRepo.CalcOrderCheck.CalcHandlersOf (DRagLint.FieldRepo.CalcOrderCheck.pas), DRagLint.FieldRepo.CalcOrderCheck.CalcOrderIssues (DRagLint.FieldRepo.CalcOrderCheck.pas) ?, DRagLint.FieldRepo.Check.CheckCalcOrder (DRagLint.FieldRepo.Check.pas) ?</para>
  /// <para>Used in units: DRagLint.FieldRepo.CalcOrderCheck, DRagLint.FieldRepo.Check</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrCalcHandler = record
    /// <summary>The DFM root component (the form) and its class.</summary>
    FormName: string;
    FormClass: string;
    /// <summary>The dataset component.</summary>
    Dataset: string;
    /// <summary>The handler method the DFM assigns to OnCalcFields.</summary>
    Handler: string;
    /// <summary>Repository tables the dataset may stand for, most specific first: UpdateOptions.UpdateTableName,
    /// UpdateTableName, TableName as the DFM states them (each also without a file extension: a BDE `Insprslt.DB`), then the
    /// dataset home `@Form.Dataset`.</summary>
    Tables: TArray<string>;
  end;

  /// <summary>One out-of-order assignment: every assignment to Field comes before the first one to Input, which its stored
  /// calc code reads.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.CalcOrderCheck.pas), DRagLint.FieldRepo.CalcOrderCheck.CalcOrderIssues (DRagLint.FieldRepo.CalcOrderCheck.pas), DRagLint.FieldRepo.CalcOrderCheck.UncoveredReads (DRagLint.FieldRepo.CalcOrderCheck.pas), DRagLint.FieldRepo.Check.CheckCalcOrder (DRagLint.FieldRepo.Check.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.CalcOrderCheck, DRagLint.FieldRepo.Check</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFrCalcOrderIssue = record
    /// <summary>The calc field (DFM FieldName) assigned too early.</summary>
    Field: string;
    /// <summary>The field its CALC_BODY reads, assigned later in the handler.</summary>
    Input: string;
    /// <summary>1-based unit lines of the LAST assignment to Field and of the FIRST one to Input.</summary>
    FieldLine: Integer;
    InputLine: Integer;
  end;

/// <summary>The datasets of a DFM whose OnCalcFields event is assigned.</summary>
/// <param name="pDfmBytes">The DFM file (text or binary).</param>
/// <param name="pFileName">Its path, for messages.</param>
/// <returns>One entry per dataset, in DFM order; empty when no dataset has a handler.</returns>
/// <exception cref="EDfmWriteError">The DFM cannot be parsed.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Check.CheckCalcOrder (DRagLint.FieldRepo.Check.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create, DRagLint.FieldRepo.DfmWrite.TDfmDocument.TryProp, System.SysUtils.ChangeFileExt, System.SysUtils.ExtractFileExt, System.SysUtils.Trim</para>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.TryProp"/>
/// <seealso cref="System.SysUtils.ChangeFileExt"/>
/// <seealso cref="System.SysUtils.ExtractFileExt"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CalcHandlersOf(const pDfmBytes: TBytes; const pFileName: string): TArray<TFrCalcHandler>;

/// <summary>Compares the assignment order of one hand-written OnCalcFields handler with stored calc dependencies.</summary>
/// <param name="pDfmBytes">The DFM file: the dataset's persistent fields (component name and FieldName).</param>
/// <param name="pFileName">The DFM path, for parse errors.</param>
/// <param name="pUnitText">The form unit's text.</param>
/// <param name="pHandler">The dataset and its handler (CalcHandlersOf).</param>
/// <param name="pDeps">Per field name (upper case) the field names (upper case) its stored calc code reads, same table.</param>
/// <returns>One issue per field and input where the handler's LAST assignment to the field comes before its FIRST one to the
/// input (the field cannot have used the input's value), fields in name order; empty when the unit has no such method,
/// every pair is in order, or the only assignments are inside DLFR regions.</returns>
/// <exception cref="EDfmWriteError">The DFM cannot be parsed.</exception>
/// <remarks>
/// A field the handler never assigns outside a DLFR region is not compared (neither as field nor as input). A field
/// first set to a default and assigned again after the input (`A := Now; ... B := ...; A := f(B)`) is in order.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.Check.CheckCalcOrder (DRagLint.FieldRepo.Check.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.CalcOrderCheck.LineOf, DRagLint.FieldRepo.CalcOrderCheck.Masked, DRagLint.FieldRepo.CalcOrderCheck.MethodText, DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create, DRagLint.FieldRepo.DfmWrite.TDfmDocument.FindObject, DRagLint.FieldRepo.DfmWrite.TDfmDocument.TryProp, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.GetKeys (+15 more)</para>
/// <para>Complexity: 12 (cyclomatic, outer body), 75 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.CalcOrderCheck.LineOf"/>
/// <seealso cref="DRagLint.FieldRepo.CalcOrderCheck.Masked"/>
/// <seealso cref="DRagLint.FieldRepo.CalcOrderCheck.MethodText"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.FindObject"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function CalcOrderIssues(const pDfmBytes: TBytes; const pFileName, pUnitText: string; const pHandler: TFrCalcHandler;
  pDeps: TDictionary<string, TArray<string>>): TArray<TFrCalcOrderIssue>;

/// <summary>The first early read of each field of a dataset that no issue covers and that is not in a DLFR region.</summary>
/// <param name="pReads">What the scan found in the unit.</param>
/// <param name="pUnitText">The unit's text.</param>
/// <param name="pDataset">The dataset component.</param>
/// <param name="pIssues">The issues of CalcOrderIssues for the same handler: a read of an issue's Input is left out from the
/// line of the issue on.</param>
/// <returns>One read per field, in the order of pReads.</returns>
function UncoveredReads(const pReads: TArray<TFrEarlyCalcRead>; const pUnitText, pDataset: string;
  const pIssues: TArray<TFrCalcOrderIssue>): TArray<TFrEarlyCalcRead>;

implementation

uses
  System.Math,
  System.RegularExpressions,
  DRagLint.FieldRepo.DfmWrite;

const
  PROP_ON_CALC = 'OnCalcFields';
  PROP_FIELD_NAME = 'FieldName';
  TABLE_PROPS: array[0..2] of string = ('UpdateOptions.UpdateTableName', 'UpdateTableName', 'TableName');
  FIELD_CLASS_SUFFIX = 'Field';
  HOME_PREFIX = '@';
  NO_POSITION_LAST = -1;
  ASSIGN_TAIL = '\s*\.\s*(?:As\w+|Value|Text)\s*:=';
  REGION_START = '{$REGION ''DLFR ';
  REGION_END = '{$ENDREGION';
  NO_POSITION = MaxInt;

function CalcHandlersOf(const pDfmBytes: TBytes; const pFileName: string): TArray<TFrCalcHandler>;
var
  VDoc: TDfmDocument;
  VI: Integer;
  VEntry: TFrCalcHandler;
  VProp, VValue: string;
begin
  Result := nil;
  VDoc := TDfmDocument.Create(pDfmBytes, pFileName);
  try
    if Length(VDoc.Objects) = 0 then
      Exit;
    for VI := 1 to High(VDoc.Objects) do
    begin
      if not VDoc.TryProp(VI, PROP_ON_CALC, VValue) or (Trim(VValue) = '') then
        Continue;
      VEntry := Default(TFrCalcHandler);
      VEntry.FormName := VDoc.Objects[0].Name;
      VEntry.FormClass := VDoc.Objects[0].ObjClass;
      VEntry.Dataset := VDoc.Objects[VI].Name;
      VEntry.Handler := Trim(VValue);
      for VProp in TABLE_PROPS do
        if VDoc.TryProp(VI, VProp, VValue) and (Trim(VValue) <> '') then
        begin
          VEntry.Tables := VEntry.Tables + [Trim(VValue)];
          if ExtractFileExt(Trim(VValue)) <> '' then // a BDE table file: Insprslt.DB
            VEntry.Tables := VEntry.Tables + [ChangeFileExt(Trim(VValue), '')];
        end;
      VEntry.Tables := VEntry.Tables + [HOME_PREFIX + VEntry.FormName + '.' + VEntry.Dataset];
      Result := Result + [VEntry];
    end;
  finally
    VDoc.Free;
  end;
end;

{ The text with comments and DLFR regions replaced by blanks (line breaks kept, so offsets and lines stay). }
function Masked(const pText: string): string;
var
  VI, VEnd: Integer;
  VChars: TArray<Char>;

  procedure Blank(pFrom, pTo: Integer);
  var
    VJ: Integer;
  begin
    for VJ := pFrom to pTo do
      if not CharInSet(VChars[VJ], [#13, #10]) then
        VChars[VJ] := ' ';
  end;

begin
  VChars := pText.ToCharArray;
  VI := 0;
  while VI < Length(VChars) do
  begin
    if pText.Substring(VI, Length(REGION_START)) = REGION_START then
    begin
      VEnd := pText.IndexOf(REGION_END, VI + 1);
      VEnd := if VEnd < 0 then High(VChars) else pText.IndexOf('}', VEnd);
      VEnd := if VEnd < 0 then High(VChars) else VEnd;
      Blank(VI, VEnd);
      VI := VEnd + 1;  // dl:ok index-possibly-out-of-range@abb6 -- REVIEWED 2026-12-18 TTSLICE2: VI starts at 0, only grows, and the while condition keeps it below Length(VChars)
    end
    else if VChars[VI] = '''' then
    begin
      VEnd := pText.IndexOf('''', VI + 1);
      VI := if VEnd < 0 then Length(VChars) else VEnd + 1;
    end
    else if pText.Substring(VI, 2) = '//' then
    begin
      VEnd := pText.IndexOf(#10, VI);
      VEnd := if VEnd < 0 then High(VChars) else VEnd - 1;
      Blank(VI, VEnd);
      VI := VEnd + 1;
    end
    else if VChars[VI] = '{' then
    begin
      VEnd := pText.IndexOf('}', VI);
      VEnd := if VEnd < 0 then High(VChars) else VEnd;
      Blank(VI, VEnd);
      VI := VEnd + 1;
    end
    else if pText.Substring(VI, 2) = '(*' then
    begin
      VEnd := pText.IndexOf('*)', VI + 2);
      VEnd := if VEnd < 0 then High(VChars) else VEnd + 1;
      Blank(VI, VEnd);
      VI := VEnd + 1;
    end
    else
      Inc(VI);
  end;
  Result := string.Create(VChars);
end;

function UncoveredReads(const pReads: TArray<TFrEarlyCalcRead>; const pUnitText, pDataset: string;
  const pIssues: TArray<TFrCalcOrderIssue>): TArray<TFrEarlyCalcRead>;
var
  VLines: TArray<string>;
  VRead, VDone: TFrEarlyCalcRead;
  VIssue: TFrCalcOrderIssue;
  VCovered: Boolean;
begin
  Result := nil;
  if Length(pReads) = 0 then
    Exit;
  VLines := Masked(pUnitText).Split([#10]);
  for VRead in pReads do
  begin
    { a blank masked line = the read stands in a DLFR region }
    VCovered := not SameText(VRead.Dataset, pDataset) or (VRead.Line < 1) or (VRead.Line > Length(VLines)) or (Trim(VLines[VRead.Line - 1]) = '');
    for VIssue in pIssues do
      VCovered := VCovered or (SameText(VIssue.Input, VRead.Field) and (VRead.Line >= VIssue.FieldLine));
    for VDone in Result do
      VCovered := VCovered or SameText(VDone.Field, VRead.Field);
    if not VCovered then
      Result := Result + [VRead];
  end;
end;

{ The masked body of `procedure Class.Method(` up to the next routine that starts a line; '' when the unit has none. }
function MethodText(const pMasked, pClass, pMethod: string; out pStart: Integer): string;
var
  VHead, VNext: TMatch;
begin
  pStart := -1;
  Result := '';
  VHead := TRegEx.Match(pMasked, '(?im)^\s*procedure\s+' + TRegEx.Escape(pClass) + '\s*\.\s*' + TRegEx.Escape(pMethod) + '\b');
  if not VHead.Success then
    Exit;
  pStart := VHead.Index - 1;
  VNext := TRegEx.Match(pMasked.Substring(pStart + VHead.Length),
    '(?im)^(?:procedure|function|constructor|destructor|class\s+(?:procedure|function)|initialization|finalization|end\.)\b');
  Result := if VNext.Success then pMasked.Substring(pStart, VHead.Length + VNext.Index - 1) else pMasked.Substring(pStart);
end;

function LineOf(const pText: string; pOffset: Integer): Integer;
var
  VI: Integer;
begin
  Result := 1;
  for VI := 0 to pOffset - 1 do
    if pText.Chars[VI] = #10 then
      Inc(Result);
end;

function CalcOrderIssues(const pDfmBytes: TBytes; const pFileName, pUnitText: string; const pHandler: TFrCalcHandler;
  pDeps: TDictionary<string, TArray<string>>): TArray<TFrCalcOrderIssue>;
var
  VDoc: TDfmDocument;
  VDataset, VI, VStart: Integer;
  VBody, VMasked, VFieldName, VField, VInput: string;
  VFirst, VLast: TDictionary<string, Integer>;
  VMatch: TMatch;
  VAt, VLastAt, VInputAt: Integer;
  VIssue: TFrCalcOrderIssue;
  VInputs: TArray<string>;
  VOrder: TList<string>;
begin
  Result := nil;
  VMasked := Masked(pUnitText);
  VBody := MethodText(VMasked, pHandler.FormClass, pHandler.Handler, VStart);
  if VBody = '' then
    Exit;
  VFirst := TDictionary<string, Integer>.Create;
  VLast := TDictionary<string, Integer>.Create;
  VOrder := TList<string>.Create;
  VDoc := TDfmDocument.Create(pDfmBytes, pFileName);
  try
    VDataset := VDoc.FindObject(pHandler.Dataset, '');
    if VDataset < 0 then
      Exit;
    for VI := VDataset + 1 to High(VDoc.Objects) do
    begin
      if (VDoc.Objects[VI].Parent <> VDataset) or not VDoc.Objects[VI].ObjClass.EndsWith(FIELD_CLASS_SUFFIX, True) or
        not VDoc.TryProp(VI, PROP_FIELD_NAME, VFieldName) then
        Continue;
      VFieldName := UpperCase(VFieldName);
      VAt := NO_POSITION;
      VLastAt := NO_POSITION_LAST;
      for VMatch in TRegEx.Matches(VBody, '(?i)(?<![\w.])(?:Self\s*\.\s*)?' + TRegEx.Escape(VDoc.Objects[VI].Name) + ASSIGN_TAIL) do
      begin
        VAt := Min(VAt, VMatch.Index - 1);
        VLastAt := Max(VLastAt, VMatch.Index - 1);
      end;
      for VMatch in TRegEx.Matches(VBody, '(?i)(?<![\w.])(?:Self\s*\.\s*)?(?:' + TRegEx.Escape(pHandler.Dataset) +
        '|DataSet)\s*\.\s*FieldByName\s*\(\s*''' + TRegEx.Escape(VFieldName) + '''\s*\)' + ASSIGN_TAIL) do
      begin
        VAt := Min(VAt, VMatch.Index - 1);
        VLastAt := Max(VLastAt, VMatch.Index - 1);
      end;
      if VAt <> NO_POSITION then
      begin
        VFirst.AddOrSetValue(VFieldName, VAt);
        VLast.AddOrSetValue(VFieldName, VLastAt);
      end;
    end;
    for VField in VFirst.Keys do
      VOrder.Add(VField);
    VOrder.Sort;
    for VField in VOrder do
    begin
      if not pDeps.TryGetValue(VField, VInputs) then
        Continue;
      VAt := VLast[VField];
      for VInput in VInputs do
        if not SameText(VInput, VField) and VFirst.TryGetValue(UpperCase(VInput), VInputAt) and (VInputAt > VAt) then
        begin
          VIssue.Field := VField;
          VIssue.Input := UpperCase(VInput);
          VIssue.FieldLine := LineOf(pUnitText, VStart + VAt);
          VIssue.InputLine := LineOf(pUnitText, VStart + VInputAt);
          Result := Result + [VIssue];
        end;
    end;
  finally
    VDoc.Free;
    VOrder.Free;
    VLast.Free;
    VFirst.Free;
  end;
end;

end.
