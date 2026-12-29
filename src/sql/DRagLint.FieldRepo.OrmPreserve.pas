unit DRagLint.FieldRepo.OrmPreserve;

(* drag-lint 1.66 -- lane ORMT2-B (ORM redo T8): repo verify-preserve, the proof that a generator run (gen-orm,
  update-orm, gen-dataservice, upgrade-orm-headers, adopt-regions) changed nothing outside the generator's regions.

  Per unit the text before and the text after the run are reduced to their OUTSIDE lines and compared line by line
  (line ends included, so CRLF -> LF is a change):
    - the body of a generator region (IsOrmGeneratedRegionId: DB-RAD / DLFR 1 .. 17, the CL- ids) is cut; its marker lines
      stay, the hash on the start marker is ignored;
    - a generator region the run inserted whole (its id is not in the before text: 16 / 17, a new BinWrite region) is
      dropped from the after text, markers and body;
    - the marker lines of an adopted region (DB-RAD A-<NAME>, adopt-regions) are dropped on both sides; its body stays
      in the comparison, so adopting changes nothing;
    - a uses clause, added and removed ones too, is compared as a list of unit names (its comments and what follows its
      semicolon are hand code and stay compared): a unit added or removed is reported (update-orm keeps the
      clauses compiling, rule 9 of the ORM redo requirements), not counted as an outside change.
  A DB-RAD 99 or any other non-generator region is hand code and compared byte for byte. *)

interface

uses
  System.Classes,
  System.SysUtils;

type
  /// <summary>Raised when the --before / --after paths cannot be paired (missing, or a file against a folder).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoPreserve.RunRepoPreserveVerb (DRagLint.CLI.RepoPreserve.pas) ?, DRagLint.FieldRepo.OrmPreserve.PreserveInputsFromPaths (DRagLint.FieldRepo.OrmPreserve.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoPreserve, DRagLint.FieldRepo.OrmPreserve</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EOrmPreserveError = class(Exception);

  /// <summary>One unit to compare: its text before and after the run.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmPreserve.pas) ?, DRagLint.CLI.RepoPreserve.Verify (DRagLint.CLI.RepoPreserve.pas) ?, DRagLint.FieldRepo.OrmPreserve.PreserveInputsFromPaths (DRagLint.FieldRepo.OrmPreserve.pas), DRagLint.FieldRepo.OrmPreserve.VerifyPreserve (DRagLint.FieldRepo.OrmPreserve.pas) ?, DRagLint.FieldRepo.OrmRun.OrmRunPreserveInputs (DRagLint.FieldRepo.OrmRun.pas) (+1 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoPreserve, DRagLint.FieldRepo.OrmPreserve, DRagLint.FieldRepo.OrmRun</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmPreserveInput = record
    /// <summary>The name reported for the unit (file name in folder mode, full path in run mode).</summary>
    Name: string;
    /// <summary>Text before the run; '' when HasBefore is False.</summary>
    Before: string;
    /// <summary>Text after the run; '' when HasAfter is False.</summary>
    After: string;
    /// <summary>False: the unit did not exist before the run (it is new).</summary>
    HasBefore: Boolean;
    /// <summary>False: the unit is gone after the run (missing).</summary>
    HasAfter: Boolean;
  end;

  /// <summary>What verify-preserve found for one unit.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmPreserve.pas), DRagLint.FieldRepo.OrmPreserve.ReportPreserve (DRagLint.FieldRepo.OrmPreserve.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmPreserveStatus = (opsCompared, opsMissing, opsNew);

  /// <summary>The verify-preserve result of one unit.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmPreserve.pas) ?, DRagLint.FieldRepo.OrmPreserve.ComparePreserve (DRagLint.FieldRepo.OrmPreserve.pas), DRagLint.FieldRepo.OrmPreserve.ReportPreserve (DRagLint.FieldRepo.OrmPreserve.pas) ?, DRagLint.FieldRepo.OrmPreserve.UsesNote (DRagLint.FieldRepo.OrmPreserve.pas) ?, DRagLint.FieldRepo.OrmPreserve.VerifyPreserve (DRagLint.FieldRepo.OrmPreserve.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.OrmPreserve</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmPreserveResult = record
    /// <summary>TOrmPreserveInput.Name.</summary>
    Name: string;
    /// <summary>Compared, missing (gone after the run: a failure) or new (not there before: not compared).</summary>
    Status: TOrmPreserveStatus;
    /// <summary>Outside lines that differ: the larger of the outside lines removed and the outside lines added (a
    /// changed line counts once). 0 = preserved.</summary>
    OutsideChanged: Integer;
    /// <summary>1-based line of the after text where the first outside difference starts; 0 when none.</summary>
    FirstAfterLine: Integer;
    /// <summary>The first differing outside lines: '- &lt;before line&gt;' and / or '+ &lt;after line&gt;' (line end
    /// removed; ' [line end differs]' when only the line end does).</summary>
    Samples: TArray<string>;
    /// <summary>Units the uses clauses gained.</summary>
    UsesAdded: TArray<string>;
    /// <summary>Units the uses clauses lost.</summary>
    UsesRemoved: TArray<string>;
  end;

/// <summary>Pairs the units of two folders (every *.pas, by file name, any case) or two files.</summary>
/// <param name="pBefore">A folder or a file: the state before the run.</param>
/// <param name="pAfter">A folder or a file: the state after the run.</param>
/// <returns>One input per file name on either side, sorted by name; a name only on the after side is new, one only on
/// the before side is missing.</returns>
/// <exception cref="EOrmPreserveError">A path does not exist, or one is a file and the other a folder.</exception>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoPreserve.Verify (DRagLint.CLI.RepoPreserve.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.OrmPreserve.ReadUnit, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.GetKeys, System.Generics.Collections.TList.AddRange/1, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.Sort/0, System.Generics.Collections.TList.TEnumerator.GetCurrent, System.Generics.Collections.TList.TEnumerator.MoveNext, System.SysUtils.Exception.CreateFmt, System.SysUtils.ExtractFileName, System.SysUtils.TStringHelper.ToUpper/0</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.OrmPreserve.ReadUnit"/>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <seealso cref="System.Generics.Collections.TDictionary.GetItem"/>
/// <seealso cref="System.Generics.Collections.TDictionary.GetKeys"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PreserveInputsFromPaths(const pBefore, pAfter: string): TArray<TOrmPreserveInput>;

/// <summary>Runs ComparePreserve on every input that exists on both sides.</summary>
/// <param name="pInputs">The units.</param>
/// <returns>One result per input, in input order.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoPreserve.Verify (DRagLint.CLI.RepoPreserve.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.OrmPreserve.ComparePreserve</para>
/// <seealso cref="DRagLint.FieldRepo.OrmPreserve.ComparePreserve"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function VerifyPreserve(const pInputs: TArray<TOrmPreserveInput>): TArray<TOrmPreserveResult>;

/// <summary>Prints the verify-preserve results.</summary>
/// <param name="pResults">The results.</param>
/// <param name="pJson">True prints one JSON document: verb, units[] (file, status, outside_changed, first_after_line,
/// uses_added, uses_removed, samples), summary (units, outside_changed, failing, missing, new).</param>
/// <param name="pOut">Receives the output; not cleared.</param>
/// <returns>0 when no unit changed outside its regions and none is missing; 1 otherwise.</returns>
/// <remarks>
/// Text: per unit 'unit &lt;name&gt; outside_changed=&lt;n&gt;[ first_after_line=&lt;k&gt;][ uses +A,-B]' and
/// its samples indented, 'missing &lt;name&gt; ...', 'new &lt;name&gt; ...', then 'repo verify-preserve: &lt;u&gt;
/// unit(s), &lt;n&gt; outside the regions changed, &lt;f&gt; failing, &lt;m&gt; missing, &lt;k&gt; new'.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoPreserve.Verify (DRagLint.CLI.RepoPreserve.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmPreserve.JsonStrings, DRagLint.FieldRepo.OrmPreserve.UsesNote, System.Classes.TStrings.Add, System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0, System.SysUtils.Format/2</para>
/// <para>Returns: if (VFailing = 0) and (VMissing = 0) then EXIT_PRESERVED</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 71 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmPreserve.JsonStrings"/>
/// <seealso cref="DRagLint.FieldRepo.OrmPreserve.UsesNote"/>
/// <seealso cref="System.Classes.TStrings.Add"/>
/// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
/// <seealso cref="System.JSON.TJSONArray.AddElement"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ReportPreserve(const pResults: TArray<TOrmPreserveResult>; pJson: Boolean; pOut: TStrings): Integer;

implementation

uses
  DRagLint.Core.Encoding,
  System.IOUtils,
  System.Math,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DRagLint.FieldRepo.OrmGen,
  DRagLint.FieldRepo.OrmUses;

const
  PAS_MASK = '*.pas';
  ADOPT_MARKER = '^\s*\{\$(END)?REGION\s+''DB-RAD A-[^'']*''\}\s*$';
  HASH_PART = ' hash=[0-9a-f]{16}''';
  USES_START = '^\s*uses(\s|$)';
  SECTION_START = '^\s*(interface|implementation)\b';
  COMMENT_LINE = '^\s*(//.*|\{[^}]*\}|\(\*((?!\*\)).)*\*\))\s*$';
  COMMENT = '\{[^}]*\}|\(\*.*?\*\)|//[^\r\n]*';
  USES_PLACEHOLDER = '<uses clause>';
  LINE_END_NOTE = ' [line end differs]';
  EXIT_PRESERVED = 0;
  EXIT_CHANGED = 1;

type
  { one outside line: its text (line end included) and its 1-based line in the unit }
  TOutLine = record
    Text: string;
    Line: Integer;
  end;

{ the lines of a text, each with its own line end (CRLF, LF or CR); the last one may have none }
function SplitKeepEnds(const pText: string): TArray<string>;
var
  VList: TList<string>;
  I, VStart: Integer;
begin
  VList := TList<string>.Create;
  try
    VStart := 1;
    I := 1;
    while I <= Length(pText) do
    begin
      if (pText[I] = #13) and (I < Length(pText)) and (pText[I + 1] = #10) then
        Inc(I);
      if CharInSet(pText[I], [#10, #13]) then
      begin
        VList.Add(Copy(pText, VStart, I - VStart + 1));
        VStart := I + 1;
      end;
      Inc(I);
    end;
    if VStart <= Length(pText) then
      VList.Add(Copy(pText, VStart, MaxInt));
    Result := VList.ToArray;
  finally
    VList.Free;
  end;
end;

function Bare(const pLine: string): string;
begin
  Result := pLine.TrimRight([#13, #10]);
end;

{ the unit names of a uses clause text: comments, 'uses', "in '..'" and separators removed }
function UsesUnits(const pClause: string): TArray<string>;
var
  VText, S: string;
  VList: TList<string>;
begin
  VText := TRegEx.Replace(pClause, '\{[^}]*\}|\(\*.*?\*\)|//[^\r\n]*', ' ', [roSingleLine]);
  VText := TRegEx.Replace(VText, '\bin\s+''[^'']*''', ' ', [roIgnoreCase]);
  VText := TRegEx.Replace(VText, '^\s*uses\b', ' ', [roIgnoreCase]);
  VList := TList<string>.Create;
  try
    for S in VText.Split([',', ';', ' ', #9, #13, #10], TStringSplitOptions.ExcludeEmpty) do
      VList.Add(S);
    Result := VList.ToArray;
  finally
    VList.Free;
  end;
end;

function ContainsText(const pList: TArray<string>; const pItem: string): Boolean;
var
  S: string;
begin
  for S in pList do
    if SameText(S, pItem) then
      Exit(True);
  Result := False;
end;

{ the items of pA that pB lacks (any case) }
function Missing(const pA, pB: TArray<string>): TArray<string>;
var
  S: string;
begin
  Result := [];
  for S in pA do
    if not ContainsText(pB, S) then
      Result := Result + [S];
end;

{ the outside lines of a unit (see the unit comment). pBeforeIds: the generator region ids of the before text, or nil
  for the before text itself (then nothing counts as inserted). pUses receives the units of every uses clause. The
  comments of a clause are hand code: emitted trimmed, whatever line they stand on. pOneSided: the sections whose clause
  only one of the two texts has -- the run added or removed it, so from the section keyword to the first other code
  the clause and the blank lines around it are no outside lines, and a comment line there is emitted trimmed too. }
function OutsideLines(const pText: string; const pBeforeIds: TArray<string>; pIsAfter: Boolean;
  const pOneSided: TArray<string>; out pUses: TArray<string>): TArray<TOutLine>;
var
  VLines: TArray<string>;
  VOut: TList<TOutLine>;
  I: Integer;
  VId: string;
  VSection: TMatch;

  procedure Emit(const pLine: string; pLineNo: Integer);
  var
    VItem: TOutLine;
  begin
    VItem.Text := pLine;
    VItem.Line := pLineNo;
    VOut.Add(VItem);
  end;

  { the uses clause that starts on line I: its units, its comments and what follows its semicolon; I moves behind it }
  procedure TakeClause;
  var
    VRest, VClause, VBehind: string;
    VEnd: Integer;
    M: TMatch;
  begin
    VRest := string.Join('', Copy(VLines, I, MaxInt));
    VEnd := Pos(';', CodeOnly(VRest));
    if VEnd = 0 then
      VEnd := Length(VRest);
    VClause := Copy(VRest, 1, VEnd);
    pUses := pUses + UsesUnits(VClause);
    for M in TRegEx.Matches(VClause, COMMENT, [roSingleLine]) do
      Emit(M.Value.Trim, I + 1);
    Inc(I, VClause.CountChar(#10));
    VBehind := Copy(VRest, VEnd + 1, MaxInt);
    VBehind := SplitKeepEnds(VBehind + #10)[0].Trim;
    if VBehind <> '' then
      Emit(VBehind, I + 1);
    Inc(I);
  end;

  { from the line behind a section keyword to the first line of other code (pOneSided) }
  procedure TakeSectionHead;
  begin
    while I <= High(VLines) do
      if Bare(VLines[I]).Trim = '' then
        Inc(I)
      else if TRegEx.IsMatch(Bare(VLines[I]), USES_START, [roIgnoreCase]) then
        TakeClause
      else if TRegEx.IsMatch(Bare(VLines[I]), COMMENT_LINE) and not IsOrmRegionStart(Bare(VLines[I]), VId) and
        not TRegEx.IsMatch(Bare(VLines[I]), ADOPT_MARKER) then
      begin
        Emit(VLines[I].Trim, I + 1);
        Inc(I);
      end
      else
        Exit;
  end;

begin
  pUses := [];
  VLines := SplitKeepEnds(pText);
  VOut := TList<TOutLine>.Create;
  try
    I := 0;
    while I <= High(VLines) do
    begin
      if TRegEx.IsMatch(Bare(VLines[I]), ADOPT_MARKER) then
      begin
        Inc(I);
        Continue;
      end;
      if IsOrmRegionStart(Bare(VLines[I]), VId) and IsOrmGeneratedRegionId(VId) then
      begin
        var VInserted: Boolean := pIsAfter and not ContainsText(pBeforeIds, VId);
        if not VInserted then
          Emit(TRegEx.Replace(VLines[I], HASH_PART, ''''), I + 1);
        Inc(I);
        while (I <= High(VLines)) and not IsOrmRegionEnd(Bare(VLines[I])) do
          Inc(I);
        if (I <= High(VLines)) and not VInserted then
          Emit(VLines[I], I + 1);
        Inc(I);
        Continue;
      end;
      if TRegEx.IsMatch(Bare(VLines[I]), USES_START, [roIgnoreCase]) then
      begin
        Emit(USES_PLACEHOLDER, I + 1);
        TakeClause;
        Continue;
      end;
      Emit(VLines[I], I + 1);
      VSection := TRegEx.Match(Bare(VLines[I]), SECTION_START, [roIgnoreCase]);
      Inc(I);
      if VSection.Success and ContainsText(pOneSided, VSection.Groups[1].Value) then
        TakeSectionHead;
    end;
    Result := VOut.ToArray;
  finally
    VOut.Free;
  end;
end;

{ the generator region ids of a text }
function GeneratedIds(const pText: string): TArray<string>;
var
  S, VId: string;
begin
  Result := [];
  for S in SplitKeepEnds(pText) do
    if IsOrmRegionStart(Bare(S), VId) and IsOrmGeneratedRegionId(VId) then
      Result := Result + [VId];
end;

{ length of the longest common subsequence of pA[pA0 .. pA1] and pB[pB0 .. pB1] (two rows) }
function LcsLength(const pA, pB: TArray<TOutLine>; pA0, pA1, pB0, pB1: Integer): Integer;
var
  VPrev, VCur: TArray<Integer>;
  I, J, VCols: Integer;
begin
  VCols := pB1 - pB0 + 2;
  if (pA1 < pA0) or (pB1 < pB0) then
    Exit(0);
  SetLength(VPrev, VCols);
  SetLength(VCur, VCols);
  for I := pA0 to pA1 do
  begin
    VCur[0] := 0;
    for J := pB0 to pB1 do
      VCur[J - pB0 + 1] := if pA[I].Text = pB[J].Text then VPrev[J - pB0] + 1 else Max(VPrev[J - pB0 + 1], VCur[J - pB0]);
    var VSwap: TArray<Integer> := VPrev;
    VPrev := VCur;
    VCur := VSwap;
  end;
  Result := VPrev[VCols - 1];
end;

{ the sections of a unit that have a uses clause }
function SectionsWithUses(const pText: string): TArray<string>;
var
  M: TMatch;
begin
  Result := [];
  for M in TRegEx.Matches(CodeOnly(pText), '^[ \t]*(interface|implementation)\b\s*uses\b', [roIgnoreCase, roMultiLine]) do
    Result := Result + [M.Groups[1].Value];
end;

{ one unit before and after a run, compared outside the generator's regions; Name is left '' }
function ComparePreserve(const pBefore, pAfter: string): TOrmPreserveResult;
var
  VB, VA: TArray<TOutLine>;
  VUsesB, VUsesA, VOneSided: TArray<string>;
  VHead, VTailB, VTailA, VLcs: Integer;
begin
  Result := Default(TOrmPreserveResult);
  Result.Status := opsCompared;
  VOneSided := Missing(SectionsWithUses(pBefore), SectionsWithUses(pAfter)) + Missing(SectionsWithUses(pAfter), SectionsWithUses(pBefore));
  VB := OutsideLines(pBefore, nil, False, VOneSided, VUsesB);
  VA := OutsideLines(pAfter, GeneratedIds(pBefore), True, VOneSided, VUsesA);
  Result.UsesAdded := Missing(VUsesA, VUsesB);
  Result.UsesRemoved := Missing(VUsesB, VUsesA);
  VHead := 0;
  while (VHead < Length(VB)) and (VHead < Length(VA)) and (VB[VHead].Text = VA[VHead].Text) do
    Inc(VHead);
  VTailB := High(VB);
  VTailA := High(VA);
  while (VTailB >= VHead) and (VTailA >= VHead) and (VB[VTailB].Text = VA[VTailA].Text) do
  begin
    Dec(VTailB);
    Dec(VTailA);
  end;
  if (VTailB < VHead) and (VTailA < VHead) then
    Exit;
  VLcs := LcsLength(VB, VA, VHead, VTailB, VHead, VTailA);
  Result.OutsideChanged := Max(VTailB - VHead + 1, VTailA - VHead + 1) - VLcs;
  if VHead <= VTailA then
    Result.FirstAfterLine := VA[VHead].Line
  else if VHead < Length(VA) then
    Result.FirstAfterLine := VA[VHead].Line
  else if Length(VA) > 0 then
    Result.FirstAfterLine := VA[High(VA)].Line;
  var VNote: string := '';
  if (VHead <= VTailB) and (VHead <= VTailA) and (Bare(VB[VHead].Text) = Bare(VA[VHead].Text)) then
    VNote := LINE_END_NOTE;
  if VHead <= VTailB then
    Result.Samples := Result.Samples + ['- ' + Bare(VB[VHead].Text) + VNote];
  if VHead <= VTailA then
    Result.Samples := Result.Samples + ['+ ' + Bare(VA[VHead].Text) + VNote];
end;

function ReadUnit(const pFile: string): string;
begin
  Result := TSourceFile.ReadAllText(pFile, TSourcePage.Machine);
end;

function PreserveInputsFromPaths(const pBefore, pAfter: string): TArray<TOrmPreserveInput>;
var
  VNames: TDictionary<string, string>;
  VKeys: TList<string>;
  S, VKey: string;
  VItem: TOrmPreserveInput;
begin
  if TFile.Exists(pBefore) and TFile.Exists(pAfter) then
  begin
    VItem.Name := ExtractFileName(pAfter);
    VItem.Before := ReadUnit(pBefore);
    VItem.After := ReadUnit(pAfter);
    VItem.HasBefore := True;
    VItem.HasAfter := True;
    Result := [VItem];
    Exit;
  end;
  if not (TDirectory.Exists(pBefore) and TDirectory.Exists(pAfter)) then
    raise EOrmPreserveError.CreateFmt('give two existing folders or two existing files (--before %s, --after %s)', [pBefore, pAfter]);
  VNames := TDictionary<string, string>.Create;
  VKeys := TList<string>.Create;
  try
    for S in TDirectory.GetFiles(pBefore, PAS_MASK) do
      VNames.AddOrSetValue(ExtractFileName(S).ToUpper, ExtractFileName(S));
    for S in TDirectory.GetFiles(pAfter, PAS_MASK) do
      VNames.AddOrSetValue(ExtractFileName(S).ToUpper, ExtractFileName(S));
    VKeys.AddRange(VNames.Keys);
    VKeys.Sort;
    Result := [];
    for VKey in VKeys do
    begin
      VItem := Default(TOrmPreserveInput);
      VItem.Name := VNames[VKey];
      VItem.HasBefore := TFile.Exists(TPath.Combine(pBefore, VItem.Name));
      VItem.HasAfter := TFile.Exists(TPath.Combine(pAfter, VItem.Name));
      if VItem.HasBefore then
        VItem.Before := ReadUnit(TPath.Combine(pBefore, VItem.Name));
      if VItem.HasAfter then
        VItem.After := ReadUnit(TPath.Combine(pAfter, VItem.Name));
      Result := Result + [VItem];
    end;
  finally
    VKeys.Free;
    VNames.Free;
  end;
end;

function VerifyPreserve(const pInputs: TArray<TOrmPreserveInput>): TArray<TOrmPreserveResult>;
var
  VIn: TOrmPreserveInput;
  VRes: TOrmPreserveResult;
begin
  Result := [];
  for VIn in pInputs do
  begin
    if VIn.HasBefore and VIn.HasAfter then
      VRes := ComparePreserve(VIn.Before, VIn.After)
    else
    begin
      VRes := Default(TOrmPreserveResult);
      VRes.Status := if VIn.HasBefore then opsMissing else opsNew;
    end;
    VRes.Name := VIn.Name;
    Result := Result + [VRes];
  end;
end;

function JsonStrings(const pItems: TArray<string>): TJSONArray;
var
  S: string;
begin
  Result := TJSONArray.Create;
  for S in pItems do
    Result.Add(S);
end;

function UsesNote(const pRes: TOrmPreserveResult): string;
var
  VParts: TArray<string>;
  S: string;
begin
  VParts := [];
  for S in pRes.UsesAdded do
    VParts := VParts + ['+' + S];
  for S in pRes.UsesRemoved do
    VParts := VParts + ['-' + S];
  Result := if Length(VParts) = 0 then '' else ' uses ' + string.Join(',', VParts);
end;

function ReportPreserve(const pResults: TArray<TOrmPreserveResult>; pJson: Boolean; pOut: TStrings): Integer;
const
  STATUS_WORD: array [TOrmPreserveStatus] of string = ('compared', 'missing', 'new');
var
  VRes: TOrmPreserveResult;
  VSum, VFailing, VMissing, VNew: Integer;
  S: string;
begin
  VSum := 0;
  VFailing := 0;
  VMissing := 0;
  VNew := 0;
  for VRes in pResults do
  begin
    Inc(VSum, VRes.OutsideChanged);
    if VRes.OutsideChanged > 0 then
      Inc(VFailing);
    if VRes.Status = opsMissing then
      Inc(VMissing);
    if VRes.Status = opsNew then
      Inc(VNew);
  end;
  Result := if (VFailing = 0) and (VMissing = 0) then EXIT_PRESERVED else EXIT_CHANGED;
  if pJson then
  begin
    var VRoot: TJSONObject := TJSONObject.Create;
    try
      VRoot.AddPair('verb', 'verify-preserve');
      var VUnits: TJSONArray := TJSONArray.Create;
      VRoot.AddPair('units', VUnits);
      for VRes in pResults do
      begin
        var VUnit: TJSONObject := TJSONObject.Create;
        VUnits.AddElement(VUnit);
        VUnit.AddPair('file', VRes.Name);
        VUnit.AddPair('status', STATUS_WORD[VRes.Status]);
        VUnit.AddPair('outside_changed', TJSONNumber.Create(VRes.OutsideChanged));
        VUnit.AddPair('first_after_line', TJSONNumber.Create(VRes.FirstAfterLine));
        VUnit.AddPair('uses_added', JsonStrings(VRes.UsesAdded));
        VUnit.AddPair('uses_removed', JsonStrings(VRes.UsesRemoved));
        VUnit.AddPair('samples', JsonStrings(VRes.Samples));
      end;
      var VSummary: TJSONObject := TJSONObject.Create;
      VRoot.AddPair('summary', VSummary);
      VSummary.AddPair('units', TJSONNumber.Create(Length(pResults)));
      VSummary.AddPair('outside_changed', TJSONNumber.Create(VSum));
      VSummary.AddPair('failing', TJSONNumber.Create(VFailing));
      VSummary.AddPair('missing', TJSONNumber.Create(VMissing));
      VSummary.AddPair('new', TJSONNumber.Create(VNew));
      pOut.Add(VRoot.ToJSON);
    finally
      VRoot.Free;
    end;
    Exit;
  end;
  for VRes in pResults do
    case VRes.Status of
      opsMissing:
        pOut.Add('missing ' + VRes.Name + ' (there before the run, gone after it)');
      opsNew:
        pOut.Add('new ' + VRes.Name + ' (not there before the run; nothing to compare)');
    else
      begin
        pOut.Add(Format('unit %s outside_changed=%d', [VRes.Name, VRes.OutsideChanged]) +
          (if VRes.OutsideChanged > 0 then Format(' first_after_line=%d', [VRes.FirstAfterLine]) else '') + UsesNote(VRes));
        for S in VRes.Samples do
          pOut.Add('  ' + S);
      end;
    end;
  pOut.Add(Format('repo verify-preserve: %d unit(s), %d outside the regions changed, %d failing, %d missing, %d new',
    [Length(pResults), VSum, VFailing, VMissing, VNew]));
end;

end.
