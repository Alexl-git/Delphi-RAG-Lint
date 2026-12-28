unit DRagLint.FieldRepo.OrmAdopt;

(* drag-lint 1.65 -- lane ORMT-B (ORM redo T4): repo adopt-regions.

  About 90 % of the generated code in the ORM3 SERVER / CLIENT units (and the boilerplate around the DB-RAD regions of
  COMMON\OBJECTS) carries no region marker, so a region-only tool cannot redo it. adopt-regions marks it: each member
  of an existing unit -- a type declaration in the interface section, a routine of the implementation section -- that
  is, whitespace aside, what the generator writes for that member is wrapped in

    {$REGION 'DB-RAD A-<NAME> hash=<16 hex>'}
    <the member, byte for byte>
    {$ENDREGION 'DB-RAD A-<NAME>'}

  Nothing else changes: removing the inserted marker lines gives the old bytes back. A member the generator does not
  write (hand code), a member that differs from it (hand-edited), a member already inside a region or crossed by one,
  and a member inside a conditional are left unmarked and listed. The A- ids are not ORM ids (OrmRegionId reads ''),
  so repo update-orm keeps an adopted region byte for byte as hand code until a generator lane claims the A- ids. *)

interface

uses
  System.Classes,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.OrmGen;  // dl:unit DRagLint.FieldRepo.OrmGen accepted -- adopt-regions finds the units by the generator's own file names (ORM_*_PREFIX, ORM_FILE_EXT); the two travel together

const
  /// <summary>Prefix of every region id adopt-regions writes: DB-RAD A-&lt;NAME&gt;.</summary>
  ORM_ADOPT_ID_PREFIX = 'A-';

type
  /// <summary>One member adopt-regions wraps in a region.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmAdopt.pas) ?, DRagLint.FieldRepo.OrmAdopt.AdoptRegionsText (DRagLint.FieldRepo.OrmAdopt.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.OrmAdopt</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmAdoptedRegion = record
    /// <summary>Region id, 'A-' + the upper-case member name ('A-CREATE', 'A-TDATASERVICE_X_SERVER'); '-2', '-3' ...
    /// behind a name the unit already uses.</summary>
    Id: string;
    /// <summary>The member as the unit names it (TDataService_X_SERVER.Create, TmcX).</summary>
    Member: string;
    /// <summary>1-based first line of the member in the old text.</summary>
    FirstLine: Integer;
    /// <summary>1-based last line of the member in the old text.</summary>
    LastLine: Integer;
    /// <summary>True when the member differs from the generator and was adopted only because of pIncludeEdited: its
    /// start marker then carries the hash of the GENERATED body, so it reads as hand-edited (REFUSED unless
    /// --overwrite-edited) to every tool that checks the hash.</summary>
    Edited: Boolean;
    /// <summary>Edited only: non-blank lines of the member no generated line matches.</summary>
    DifferingLines: Integer;
    /// <summary>The OrmLegacyForm names the match needed (ORM_LEGACY_FORM_NAMES, in their order); empty for a member
    /// that equals the generator whitespace aside, and for an Edited one.</summary>
    LegacyForms: TArray<string>;
  end;

  /// <summary>One member the generator writes that adopt-regions leaves unmarked.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmAdopt.pas) ?, DRagLint.FieldRepo.OrmAdopt.AdoptRegionsText (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmAdopt.DifferenceOf (DRagLint.FieldRepo.OrmAdopt.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.OrmAdopt</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmKeptMember = record
    /// <summary>The member as the unit names it.</summary>
    Member: string;
    /// <summary>Why: 'n line(s) the generator does not write', 'differs from the generator ...', 'inside the region
    /// ''&lt;name&gt;''', 'a region marker crosses the member', 'inside or across a conditional'.</summary>
    Reason: string;
    /// <summary>1-based first line in the old text.</summary>
    FirstLine: Integer;
    /// <summary>1-based last line in the old text.</summary>
    LastLine: Integer;
    /// <summary>Non-blank lines of the member no generated line matches (0 for the reasons that are not a
    /// difference).</summary>
    DifferingLines: Integer;
  end;

  /// <summary>The adopt-regions plan of one unit.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmAdopt.pas) ?, DRagLint.FieldRepo.OrmAdopt.AddAdoptJson (DRagLint.FieldRepo.OrmAdopt.pas) ?, DRagLint.FieldRepo.OrmAdopt.AdoptRegionsText (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmAdopt.PlanAdoptRegions (DRagLint.FieldRepo.OrmAdopt.pas) ?, DRagLint.FieldRepo.OrmAdopt.PlanAdoptRegions.One (DRagLint.FieldRepo.OrmAdopt.pas) ? (+1 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.OrmAdopt</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmAdoptUnit = record
    /// <summary>The file change (NewText = OldText plus the marker lines; ockUnchanged when nothing is adopted).</summary>
    Change: TOrmFileChange;
    /// <summary>The members wrapped, in text order.</summary>
    Adopted: TArray<TOrmAdoptedRegion>;
    /// <summary>The generated members left unmarked, in text order.</summary>
    Kept: TArray<TOrmKeptMember>;
    /// <summary>The members the generator does not write at all (hand code), in text order.</summary>
    HandMembers: TArray<string>;
  end;

/// <summary>Plans repo adopt-regions for i&lt;T&gt;.PAS / u&lt;T&gt;.PAS in pCodeDir, u&lt;T&gt;_SERVER.PAS in pServerDir and
/// u&lt;T&gt;_CLIENT.PAS in pClientDir per table (an empty folder argument skips that kind).</summary>
/// <param name="pRepo">Open repository.</param>
/// <param name="pCodeDir">Folder of the i/u units; '' = skip them.</param>
/// <param name="pServerDir">Folder of the _SERVER units; '' = skip them.</param>
/// <param name="pClientDir">Folder of the _CLIENT units; '' = skip them.</param>
/// <param name="pTables">Tables; empty = every repository table.</param>
/// <param name="pSkipped">Receives one line per missing file, per table without a FIELD_KIND = 1 row or with an untyped
/// column, and one '&lt;file&gt;: REFUSED, the unit is left unchanged: &lt;why&gt;' line per refused unit; not cleared.</param>
/// <param name="pIncludeEdited">Passed to AdoptRegionsText (--include-edited).</param>
/// <returns>One entry per existing, not refused unit, in table order (i, u, _SERVER, _CLIENT).</returns>
/// <exception cref="EOrmGenError">A named table is not in the repository.</exception>
/// <remarks>
/// The generated forms compared: GenerateNewTableObject for i / u; the fat (TableTools) and the thin (1.59)
/// GenerateNewServerObject / GenerateNewClientObject for _SERVER / _CLIENT. Reads files only.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DataServiceGen.RunOrmGenVerb (DRagLint.FieldRepo.DataServiceGen.pas)</para>
/// <para>Calls: AdoptRegionsText, DRagLint.FieldRepo.OrmAdopt.CheckedTables, DRagLint.FieldRepo.OrmAdopt.PlanAdoptRegions.One, DRagLint.FieldRepo.OrmGen.OrmJoinLines, DRagLint.FieldRepo.OrmGen.RefuseTypeless, DRagLint.FieldRepo.OrmGen.TOrmGenerator.Create, DRagLint.FieldRepo.OrmGen.TOrmGenerator.FieldCount, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewClientObject, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewServerObject, DRagLint.FieldRepo.OrmGen.TOrmGenerator.GenerateNewTableObject (+9 more)</para>
/// <para>Returns: VList.ToArray</para>
/// <para>Catches: EOrmRegionError (swallowed)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.OrmAdopt.CheckedTables"/>
/// <seealso cref="DRagLint.FieldRepo.OrmAdopt.PlanAdoptRegions.One"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.OrmJoinLines"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.RefuseTypeless"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.TOrmGenerator.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function PlanAdoptRegions(pRepo: TFDConnection; const pCodeDir, pServerDir, pClientDir: string;
  const pTables: TArray<string>; pSkipped: TStrings; pIncludeEdited: Boolean = False): TArray<TOrmAdoptUnit>;

/// <summary>Prints (and with pApply writes) an adopt-regions plan.</summary>
/// <param name="pUnits">The plan.</param>
/// <param name="pApply">True writes every changed unit (ApplyOrmChanges: 7-bit ASCII, line ends as in the text).</param>
/// <param name="pBackup">True copies a unit to &lt;file&gt;.BCK&lt;n&gt; before it is written.</param>
/// <param name="pJson">True prints one JSON document (OrmPlanJson plus "adopted", "kept", "hand_members" per unit and
/// "adopted" / "kept" in the summary) instead of the text.</param>
/// <param name="pSkipped">The skipped lines of the plan.</param>
/// <param name="pOut">Receives the output; not cleared.</param>
/// <param name="pRunDir">1.66 ORMT2-B (T10): with pApply, the folder the run is recorded in (ApplyOrmChangesRun); '' = none.</param>
/// <remarks>
/// Text: per unit 'new|changed|unchanged &lt;file&gt;', then ' adopt &lt;id&gt;: lines a-b (n line(s))',
/// ' keep &lt;member&gt;: &lt;reason&gt;' and ' hand members: n (not written by the generator, left unmarked)'; then
/// 'skipped &lt;line&gt;', the diffs (dry run), and 'repo adopt-regions: &lt;n&gt; new, &lt;c&gt; changed, &lt;u&gt;
/// unchanged, &lt;s&gt; skipped; &lt;a&gt; region(s) to adopt, &lt;k&gt; member(s) kept; dry run' (or '...; &lt;w&gt;
/// written').
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DataServiceGen.RunOrmGenVerb (DRagLint.FieldRepo.DataServiceGen.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.OrmAdopt.AddAdoptJson, DRagLint.FieldRepo.OrmGen.OrmChangeDiff, DRagLint.FieldRepo.OrmGen.OrmSplitLines, DRagLint.FieldRepo.OrmPlanJson.OrmPlanJson, DRagLint.FieldRepo.OrmRun.AddOrmRunJson, DRagLint.FieldRepo.OrmRun.AddOrmRunLine, DRagLint.FieldRepo.OrmRun.ApplyOrmChangesRun, System.Classes.TStrings.Add, System.Classes.TStrings.GetCount (+9 more)</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 65 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmAdopt.AddAdoptJson"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.OrmChangeDiff"/>
/// <seealso cref="DRagLint.FieldRepo.OrmGen.OrmSplitLines"/>
/// <seealso cref="DRagLint.FieldRepo.OrmPlanJson.OrmPlanJson"/>
/// <seealso cref="DRagLint.FieldRepo.OrmRun.AddOrmRunJson"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ReportAdoptPlan(const pUnits: TArray<TOrmAdoptUnit>; pApply, pBackup, pJson: Boolean; pSkipped, pOut: TStrings;
  const pRunDir: string = '');

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Character,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  DRagLint.Core.Encoding,
  DRagLint.FieldRepo.HandlersRegions,
  DRagLint.FieldRepo.OrmBlocks,
  DRagLint.FieldRepo.OrmLegacyForm,
  DRagLint.FieldRepo.OrmNames,
  DRagLint.FieldRepo.OrmPlanJson,
  DRagLint.FieldRepo.OrmPublicBase,
  DRagLint.FieldRepo.OrmRun;

const
  SUB_ADOPT = 'adopt-regions';
  KW_REGION = 'REGION';
  KW_ENDREGION = 'ENDREGION';
  IF_KEYWORDS: array [0 .. 3] of string = ('IF', 'IFDEF', 'IFNDEF', 'IFOPT');
  END_KEYWORDS: array [0 .. 1] of string = ('ENDIF', 'IFEND');
  DBRAD_WORD = 'DB-RAD ';
  DBRAD_ADOPT = DBRAD_WORD + ORM_ADOPT_ID_PREFIX;
  ORM_KEY_PREFIX = 'ORM:';
  AUTO_BEGIN = '<!-- drag-lint:auto BEGIN -->';
  AUTO_END = '<!-- drag-lint:auto END -->';
  PAT_DECL = '^(\s*)([A-Za-z_]\w*)\s*=\s*(?:packed\s+)?(?:class|interface|record|dispinterface)\b';
  PAT_FORWARD = '=\s*(?:class|interface|dispinterface)\s*(?:\([^)]*\))?\s*;\s*$';
  PAT_CLASS_OF = '=\s*class\s+of\b';
  PAT_ROUTINE = '^(?:class\s+)?(?:procedure|function|constructor|destructor|operator)\s+([A-Za-z_][\w.]*)';
  PAT_IMPL = '^\s*implementation\b';
  PAT_GUID = '\[''\{[0-9A-Fa-f\-]{36}\}''\]';
  GUID_MASK = '[GUID]';
  PAT_HASH = '\s+hash=[0-9a-f]{16}$';
  KIND_WORD: array [TOrmChangeKind] of string = ('new', 'changed', 'unchanged');
  { characters reserved per adopted member for its two marker lines (a guess; the builder grows past it) }
  MARKER_PAIR_CAPACITY = 128;

type
  { One member of a unit: 0-based first and last line. }
  TMember = record
    Name: string;
    Key: string;
    ShortName: string;
    First: Integer;
    Last: Integer;
  end;

  { One paired region: 0-based lines of its two markers. }
  TRegionSpan = record
    Name: string;
    StartLine: Integer;
    EndLine: Integer;
  end;

  { The lines of a text: raw (with line ends), code (comments / strings / directives blanked, no line ends). }
  TLineModel = record
    Raw: TArray<string>;
    Code: TArray<string>;
    Starts: TArray<Integer>;
  end;

function Rx(const pPattern: string): TRegEx;
begin
  Result := TRegEx.Create(pPattern, [roIgnoreCase]);
end;

{ Lines of pText; Raw[i] keeps its line end, the last line may have none. }
function BuildLines(const pText, pCode: string): TLineModel;
var
  VFirst, VPos: Integer;
  VStarts: TList<Integer>;
begin
  VStarts := TList<Integer>.Create;
  try
    VFirst := 1;
    VPos := 1;
    while VPos <= Length(pText) do
    begin
      if pText[VPos] = #10 then
      begin
        VStarts.Add(VFirst);
        VFirst := VPos + 1;
      end;
      Inc(VPos);
    end;
    if VFirst <= Length(pText) then
      VStarts.Add(VFirst);
    Result.Starts := VStarts.ToArray;
    SetLength(Result.Raw, VStarts.Count);
    SetLength(Result.Code, VStarts.Count);
    for VPos := 0 to VStarts.Count - 1 do
    begin
      VFirst := if VPos < VStarts.Count - 1 then VStarts[VPos + 1] else Length(pText) + 1;
      Result.Raw[VPos] := Copy(pText, VStarts[VPos], VFirst - VStarts[VPos]);
      Result.Code[VPos] := Copy(pCode, VStarts[VPos], VFirst - VStarts[VPos]).TrimRight([#13, #10]);
    end;
  finally
    VStarts.Free;
  end;
end;

{ 0-based line of a 1-based offset. }
function LineOf(const pModel: TLineModel; pPos: Integer): Integer;
var
  VLow, VHigh, VMid: Integer;
begin
  VLow := 0;
  VHigh := High(pModel.Starts);
  while VLow < VHigh do
  begin
    VMid := (VLow + VHigh + 1) div 2;
    if pModel.Starts[VMid] <= pPos then
      VLow := VMid
    else
      VHigh := VMid - 1;
  end;
  Result := VLow;
end;

{ The region pairs of a scanned text; False when they do not nest. }
function PairRegions(const pScan: TPasScan; const pModel: TLineModel; out pRegions: TArray<TRegionSpan>): Boolean;
var
  VStack: TList<TRegionSpan>;
  VDirective: TPasDirective;
  VSpan: TRegionSpan;
begin
  pRegions := nil;
  VStack := TList<TRegionSpan>.Create;
  try
    for VDirective in pScan.Directives do
      if VDirective.Keyword = KW_REGION then
      begin
        VSpan.Name := VDirective.RegionName;
        VSpan.StartLine := LineOf(pModel, VDirective.Start);
        VSpan.EndLine := -1;
        VStack.Add(VSpan);
      end
      else if VDirective.Keyword = KW_ENDREGION then
      begin
        if VStack.Count = 0 then
          Exit(False);
        VSpan := VStack.Last;
        VStack.Delete(VStack.Count - 1);
        VSpan.EndLine := LineOf(pModel, VDirective.Start);
        pRegions := pRegions + [VSpan];
      end;
    Result := VStack.Count = 0;
  finally
    VStack.Free;
  end;
end;

{ The members of a unit (see AdoptRegionsText). }
function FindMembers(const pModel: TLineModel): TArray<TMember>;
var
  VLine, VEnd: Integer;
  VImpl: Boolean;
  VMatch: TMatch;
  VMember: TMember;
  VCounts: TDictionary<string, Integer>;
  VCount: Integer;
  VEndPattern: string;
begin
  Result := nil;
  VImpl := False;
  VCounts := TDictionary<string, Integer>.Create;
  try
    VLine := 0;
    while VLine <= High(pModel.Code) do
    begin
      if not VImpl and Rx(PAT_IMPL).IsMatch(pModel.Code[VLine]) then
      begin
        VImpl := True;
        Inc(VLine);
        Continue;
      end;
      VMember := Default(TMember);
      VEndPattern := '';
      if VImpl then
      begin
        VMatch := Rx(PAT_ROUTINE).Match(pModel.Code[VLine]);
        if VMatch.Success then
        begin
          VMember.Name := VMatch.Groups[1].Value;
          VEndPattern := '^end\s*;';
        end;
      end
      else
      begin
        VMatch := Rx(PAT_DECL).Match(pModel.Code[VLine]);
        if VMatch.Success and not Rx(PAT_FORWARD).IsMatch(pModel.Code[VLine]) and not Rx(PAT_CLASS_OF).IsMatch(pModel.Code[VLine]) then
        begin
          VMember.Name := VMatch.Groups[2].Value;
          VEndPattern := '^' + VMatch.Groups[1].Value + 'end\s*;';
        end;
      end;
      VEnd := -1;
      if VEndPattern <> '' then
        for var VNext := VLine + 1 to High(pModel.Code) do
          if Rx(VEndPattern).IsMatch(pModel.Code[VNext]) then
          begin
            VEnd := VNext;
            Break;
          end;
      if VEnd < 0 then
      begin
        Inc(VLine);
        Continue;
      end;
      VMember.First := VLine;
      VMember.Last := VEnd;
      VMember.ShortName := VMember.Name.Substring(VMember.Name.LastIndexOf('.') + 1).ToUpper;
      if not VCounts.TryGetValue(VMember.Name.ToUpper, VCount) then
        VCount := 0;
      Inc(VCount);
      VCounts.AddOrSetValue(VMember.Name.ToUpper, VCount);
      VMember.Key := VMember.Name.ToUpper + '#' + VCount.ToString;
      Result := Result + [VMember];
      VLine := VEnd + 1;
    end;
  finally
    VCounts.Free;
  end;
end;

{ The id a nested region is compared and hashed by. }
function RegionKey(const pName: string): string;
var
  VOrm: string;
begin
  VOrm := OrmRegionId(pName);
  Result := if VOrm <> '' then ORM_KEY_PREFIX + VOrm else Rx(PAT_HASH).Replace(pName.Trim, '').ToUpper;
end;

// The member's lines with every region nested in it replaced by one REGION directive line naming its key.
function MaskedMember(const pModel: TLineModel; const pMember: TMember; const pRegions: TArray<TRegionSpan>): string;
var
  VLine: Integer;
  VSkipTo: Integer;
  VBuilder: TStringBuilder;
  VRegion: TRegionSpan;
begin
  VBuilder := TStringBuilder.Create;
  try
    VLine := pMember.First;
    while VLine <= pMember.Last do
    begin
      VSkipTo := -1;
      for VRegion in pRegions do
        if (VRegion.StartLine = VLine) and (VRegion.EndLine <= pMember.Last) and (VRegion.EndLine > VSkipTo) then
        begin
          VSkipTo := VRegion.EndLine;
          VBuilder.Append('{$REGION ''').Append(RegionKey(VRegion.Name)).Append('''}').Append(#13#10);
        end;
      if VSkipTo >= 0 then
        VLine := VSkipTo + 1
      else
      begin
        VBuilder.Append(pModel.Raw[VLine]);
        Inc(VLine);
      end;
    end;
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
end;

{ A masked member without its auto doc blocks, its GUIDs masked; line ends kept. }
function Prepared(const pMasked: string): string;
var
  VBuilder: TStringBuilder;
  VLine: string;
  VInAuto: Boolean;
begin
  VBuilder := TStringBuilder.Create;
  try
    VInAuto := False;
    for VLine in pMasked.Split([#10]) do
    begin
      if VLine.Contains(AUTO_BEGIN) then
        VInAuto := True;
      if not VInAuto then
        VBuilder.Append(Rx(PAT_GUID).Replace(VLine, GUID_MASK)).Append(#10);
      if VLine.Contains(AUTO_END) then
        VInAuto := False;
    end;
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
end;

{ The strict comparison form of a masked member: Prepared, then no whitespace. }
function Normalized(const pMasked: string): string;
var
  VBuilder: TStringBuilder;
  VChar: Char;
begin
  VBuilder := TStringBuilder.Create;
  try
    for VChar in Prepared(pMasked) do
      if not VChar.IsWhiteSpace then
        VBuilder.Append(VChar);
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
end;

{ Generated members: key -> masked texts (one per generated form that has the member). }
procedure CollectGenerated(const pText: string; pInto: TObjectDictionary<string, TList<string>>);
var
  VScan: TPasScan;
  VModel: TLineModel;
  VRegions: TArray<TRegionSpan>;
  VMember: TMember;
  VList: TList<string>;
begin
  VScan := ScanPascal(pText);
  VModel := BuildLines(pText, VScan.Code);
  if not PairRegions(VScan, VModel, VRegions) then
    VRegions := nil;
  for VMember in FindMembers(VModel) do
  begin
    if not pInto.TryGetValue(VMember.Key, VList) then
    begin
      VList := TList<string>.Create;
      pInto.Add(VMember.Key, VList);
    end;
    VList.Add(MaskedMember(VModel, VMember, VRegions));
  end;
end;

{ '' or why a member must stay unmarked although the generator writes it; pSilent = already adopted. }
function Obstacle(const pMember: TMember; const pRegions: TArray<TRegionSpan>; const pScan: TPasScan;
  const pModel: TLineModel; out pSilent: Boolean): string;
var
  VRegion: TRegionSpan;
  VInFirst, VInLast: Boolean;
  VDirective: TPasDirective;
  VDepth, VLine: Integer;
begin
  pSilent := False;
  for VRegion in pRegions do
  begin
    if (VRegion.StartLine < pMember.First) and (VRegion.EndLine > pMember.Last) then
    begin
      pSilent := StartsText(DBRAD_ADOPT, VRegion.Name) or (OrmRegionId(VRegion.Name) <> '');
      Exit(Format('inside the region ''%s''', [VRegion.Name]));
    end;
    VInFirst := InRange(VRegion.StartLine, pMember.First, pMember.Last);
    VInLast := InRange(VRegion.EndLine, pMember.First, pMember.Last);
    if VInFirst <> VInLast then
      Exit('a region marker crosses the member');
  end;
  if pScan.IfDepthAt(pModel.Starts[pMember.First]) > 0 then
    Exit('inside or across a conditional');
  VDepth := 0;
  for VDirective in pScan.Directives do
  begin
    VLine := LineOf(pModel, VDirective.Start);
    if (VLine < pMember.First) or (VLine > pMember.Last) then
      Continue;
    if MatchStr(VDirective.Keyword, IF_KEYWORDS) then
      Inc(VDepth)
    else if MatchStr(VDirective.Keyword, END_KEYWORDS) then
      Dec(VDepth);
    if VDepth < 0 then
      Exit('inside or across a conditional');
  end;
  Result := if VDepth <> 0 then 'inside or across a conditional' else '';
end;

{ A-<short name>, unique in the unit. }
function NewId(const pShortName: string; pUsed: TStrings): string;
var
  VSuffix: Integer;
begin
  Result := ORM_ADOPT_ID_PREFIX + pShortName;
  VSuffix := 1;
  while pUsed.IndexOf(Result) >= 0 do
  begin
    Inc(VSuffix);
    Result := ORM_ADOPT_ID_PREFIX + pShortName + '-' + VSuffix.ToString;
  end;
  pUsed.Add(Result);
end;

{ The leading blanks of a line. }
function IndentOf(const pLine: string): string;
var
  VLen: Integer;
begin
  VLen := 0;
  while (VLen < pLine.Length) and CharInSet(pLine.Chars[VLen], [' ', #9]) do
    Inc(VLen);
  Result := pLine.Substring(0, VLen);
end;

{ The kept entry of a member that differs from every generated form. }
function DifferenceOf(const pMember: TMember; const pMasked: string; pForms: TList<string>; out pBest: string): TOrmKeptMember;
var
  VForm: string;
  VOld, VNew, VCount: Integer;
begin
  pBest := pForms[0];
  Result := Default(TOrmKeptMember);
  Result.Member := pMember.Name;
  Result.FirstLine := pMember.First + 1;
  Result.LastLine := pMember.Last + 1;
  VOld := MaxInt;
  VNew := MaxInt;
  for VForm in pForms do
  begin
    VCount := ReplacedLineCount(pMasked, VForm);
    if VCount < VOld then
    begin
      VOld := VCount;
      pBest := VForm;
    end;
    VNew := Min(VNew, ReplacedLineCount(VForm, pMasked));
  end;
  Result.DifferingLines := VOld;
  Result.Reason := if VOld > 0 then Format('%d line(s) the generator does not write', [VOld])
    else Format('differs from the generator (%d generated line(s) missing or moved)', [VNew]);
end;

/// <summary>Wraps the generated, unmarked members of one unit in DB-RAD A- regions.</summary>
/// <param name="pOld">The unit text.</param>
/// <param name="pGenerated">What the generator writes for this unit; more than one text when it has more than one
/// form (the fat and the thin data service). A member matches when it equals the same-named member of any of them.</param>
/// <param name="pUnit">Receives Adopted / Kept / HandMembers (Change is left to the caller).</param>
/// <param name="pIncludeEdited">False (default): a member that differs from the generator is kept unmarked. True: it is
/// adopted too, Edited, with the hash of the closest generated form on its start marker (not of its own body), so the
/// hash rule of update-orm reads it as hand-edited and nothing overwrites it without --overwrite-edited.</param>
/// <returns>The new text: pOld with a start marker line before and an end marker line behind each adopted member, in
/// the indentation of the member's first line and the line end of the unit (EolOf). pOld when nothing is adopted.</returns>
/// <exception cref="EOrmRegionError">The unit is refused and must be left unchanged: it holds a byte above 127, a comment
/// or string left open, regions that do not nest, or markers repo update-orm refuses (OrmRegionIds).</exception>
/// <remarks>
/// <para>Members: in the interface section a 'T... = class / interface / record' declaration up to the 'end;' of its
/// own indentation; in the implementation section a routine whose header starts in column 1 up to the next 'end;' in
/// column 1. Comments, strings and directives are blanked before the structure is read (ScanPascal), so code in a
/// comment is never a member. Members match by name and occurrence.</para>
/// <para>Comparison (both sides): every region nested in the member is replaced by its id (an ORM region by
/// 'ORM:&lt;id&gt;', any other by its name without a hash), drag-lint:auto BEGIN..END doc blocks are dropped, an
/// interface GUID literal is masked, then all whitespace is removed. A nested region is part of the adopted member, so
/// repo update-orm can still rewrite it.</para>
/// <para>Legacy forms (1.65 ORMT-T3): a member that fails that strict comparison is compared once more under the named
/// equivalences of DRagLint.FieldRepo.OrmLegacyForm (OrmLegacyMatch); equal there, it is adopted as generated (its own
/// hash, not Edited) and LegacyForms names the forms the match needed. Every other difference keeps it.</para>
/// <para>Hash: OrmContentHash of the member with every nested region replaced by a '{$REGION ''&lt;id&gt;''}' line, so a
/// later update-orm of a nested region does not make the adopted region read hand-edited.</para>
/// <para>A second run adopts nothing new: a member inside a DB-RAD A- region, or inside a numbered ORM region (already
/// the generator's), is skipped silently.</para>
/// </remarks>
function AdoptRegionsText(const pOld: string; const pGenerated: TArray<string>; out pUnit: TOrmAdoptUnit;
  pIncludeEdited: Boolean): string;
var
  VScan: TPasScan;
  VModel: TLineModel;
  VRegions: TArray<TRegionSpan>;
  VGenerated: TObjectDictionary<string, TList<string>>;
  VForms: TList<string>;
  VMember: TMember;
  VMasked, VReason, VEol, VIndent, VText, VHashed: string;
  VSilent, VMatched: Boolean;
  VNeeded: TOrmLegacyForms;
  VUsed: TStringList;
  VAdopt: TOrmAdoptedRegion;
  VStarts, VEnds: TDictionary<Integer, string>;
  VBuilder: TStringBuilder;
  VRegion: TRegionSpan;
begin
  pUnit := Default(TOrmAdoptUnit);
  if not IsAsciiText(pOld) then
    raise EOrmRegionError.Create('the unit holds a byte above 127; adopt-regions writes 7-bit ASCII only');
  OrmRegionIds(pOld);
  VScan := ScanPascal(pOld);
  if VScan.Problem <> '' then
    raise EOrmRegionError.Create(VScan.Problem);
  VModel := BuildLines(pOld, VScan.Code);
  if not PairRegions(VScan, VModel, VRegions) then
    raise EOrmRegionError.Create('the regions do not nest');
  VEol := EolOf(pOld);
  VGenerated := TObjectDictionary<string, TList<string>>.Create([doOwnsValues]);
  VUsed := TStringList.Create;
  VStarts := TDictionary<Integer, string>.Create;
  VEnds := TDictionary<Integer, string>.Create;
  try
    VUsed.CaseSensitive := False;
    for VRegion in VRegions do
      if StartsText(DBRAD_ADOPT, VRegion.Name) then
        VUsed.Add(Rx(PAT_HASH).Replace(VRegion.Name.Trim, '').Substring(Length(DBRAD_WORD)));
    for VText in pGenerated do
      CollectGenerated(VText, VGenerated);
    for VMember in FindMembers(VModel) do
    begin
      if not VGenerated.TryGetValue(VMember.Key, VForms) then
      begin
        pUnit.HandMembers := pUnit.HandMembers + [VMember.Name];
        Continue;
      end;
      VReason := Obstacle(VMember, VRegions, VScan, VModel, VSilent);
      if VSilent then
        Continue;
      if VReason <> '' then
      begin
        var VKept: TOrmKeptMember := Default(TOrmKeptMember);
        VKept.Member := VMember.Name;
        VKept.Reason := VReason;
        VKept.FirstLine := VMember.First + 1;
        VKept.LastLine := VMember.Last + 1;
        pUnit.Kept := pUnit.Kept + [VKept];
        Continue;
      end;
      VMasked := MaskedMember(VModel, VMember, VRegions);
      VMatched := False;
      { 2.11: the member as the generator writes it now, and as 2.10 wrote it }
      for VText in VForms.ToArray do
        VForms.AddRange([OrmWithBlocks(VText), OrmTextOf210(VText)]);
      for VText in VForms do
        if Normalized(VText) = Normalized(VMasked) then
          VMatched := True;
      VAdopt := Default(TOrmAdoptedRegion);
      if not VMatched then
        for VText in VForms do
          if OrmLegacyMatch(Prepared(VMasked), Prepared(VText), VNeeded) then
          begin
            VMatched := True;
            VAdopt.LegacyForms := OrmLegacyFormNames(VNeeded);
            Break;
          end;
      VHashed := VMasked;
      if not VMatched then
      begin
        var VDiff: TOrmKeptMember := DifferenceOf(VMember, VMasked, VForms, VHashed);
        if not pIncludeEdited then
        begin
          pUnit.Kept := pUnit.Kept + [VDiff];
          Continue;
        end;
        VAdopt.Edited := True;
        VAdopt.DifferingLines := VDiff.DifferingLines;
      end;
      VAdopt.Id := NewId(VMember.ShortName, VUsed);
      VAdopt.Member := VMember.Name;
      VAdopt.FirstLine := VMember.First + 1;
      VAdopt.LastLine := VMember.Last + 1;
      pUnit.Adopted := pUnit.Adopted + [VAdopt];
      VIndent := IndentOf(VModel.Raw[VMember.First]);
      VStarts.Add(VMember.First, VIndent + OrmStartMarker(DBRAD_WORD + VAdopt.Id, VHashed) + VEol);
      VEnds.Add(VMember.Last, VIndent + Format('{$ENDREGION ''%s%s''}', [DBRAD_WORD, VAdopt.Id]) + VEol);
    end;
    if pUnit.Adopted = nil then
      Exit(pOld);
    VBuilder := TStringBuilder.Create(Length(pOld) + VStarts.Count * MARKER_PAIR_CAPACITY);
    try
      for var VLine := 0 to High(VModel.Raw) do
      begin
        if VStarts.TryGetValue(VLine, VText) then
          VBuilder.Append(VText);
        VBuilder.Append(VModel.Raw[VLine]);
        if VEnds.TryGetValue(VLine, VText) then
        begin
          if not VModel.Raw[VLine].EndsWith(#10) then
            VBuilder.Append(VEol);
          VBuilder.Append(VText);
        end;
      end;
      Result := VBuilder.ToString;
    finally
      VBuilder.Free;
    end;
  finally
    VEnds.Free;
    VStarts.Free;
    VUsed.Free;
    VGenerated.Free;
  end;
end;

{ Table names, checked against the repository (as PlanUpdateOrm). }
function CheckedTables(pGen: TOrmGenerator; const pTables: TArray<string>): TArray<string>;
var
  VAll: TArray<string>;
begin
  VAll := pGen.TableNames;
  if Length(pTables) = 0 then
    Exit(VAll);
  for var VTable in pTables do
    if not MatchText(VTable, VAll) then
      raise EOrmGenError.CreateFmt('Table <%s> is not in the repository', [VTable]);
  Result := pTables;
end;

function PlanAdoptRegions(pRepo: TFDConnection; const pCodeDir, pServerDir, pClientDir: string;
  const pTables: TArray<string>; pSkipped: TStrings; pIncludeEdited: Boolean): TArray<TOrmAdoptUnit>;
var
  VGen: TOrmGenerator;
  VList: TList<TOrmAdoptUnit>;
  VIntf, VImpl: TStringList;


  procedure One(const pFile: string; const pForms: TArray<string>);
  var
    VOld, VNew: string;
    VUnit: TOrmAdoptUnit;
  begin
    if not TFile.Exists(pFile) then
    begin
      pSkipped.Add(pFile + ': file does not exist');
      Exit;
    end;
    VOld := ReadSourceFileText(pFile);
    try
      VNew := AdoptRegionsText(VOld, pForms, VUnit, pIncludeEdited);
      VUnit.Change.FileName := pFile;
      VUnit.Change.OldText := VOld;
      VUnit.Change.NewText := VNew;
      VUnit.Change.Kind := if VNew = VOld then ockUnchanged else ockChanged;
      for var VAdopt in VUnit.Adopted do
        VUnit.Change.Regions := VUnit.Change.Regions + [Format('%s: %d', [VAdopt.Id, VAdopt.LastLine - VAdopt.FirstLine + 1])];
      VList.Add(VUnit);
    except
      on E: EOrmRegionError do
        pSkipped.Add(pFile + ': REFUSED, the unit is left unchanged: ' + E.Message);
    end;
  end;

begin
  VList := TList<TOrmAdoptUnit>.Create;
  VGen := TOrmGenerator.Create(pRepo);
  VIntf := TStringList.Create;
  VImpl := TStringList.Create;
  try
    for var VTable in CheckedTables(VGen, pTables) do
    begin
      var VIdent: string := OrmIdentifier(VTable);
      VGen.LoadTable(VTable);  // dl:ok query-in-loop@9da8 -- REVIEWED 2026-12-02 v165 ORMT-B: one generator load per table is the plan itself (PlanUpdateOrm does the same); adopt-regions runs once per redo, not per keystroke
      if VGen.FieldCount = 0 then
      begin
        pSkipped.Add(VTable + ': no field row with FIELD_KIND = 1; units left unchanged');
        Continue;
      end;
      if RefuseTypeless(pRepo, VTable, ORM_PAS_PREFIX + VIdent + ORM_FILE_EXT, pSkipped) then
        Continue;
      if pCodeDir <> '' then
      begin
        VIntf.Clear;
        VImpl.Clear;
        VGen.GenerateNewTableObject(VTable, VIntf, VImpl);  // dl:ok query-in-loop@17a8 -- REVIEWED 2026-12-02 v165 ORMT-B: one generator load per table is the plan itself (PlanUpdateOrm does the same); adopt-regions runs once per redo, not per keystroke
        One(TPath.Combine(pCodeDir, ORM_INTF_PREFIX + VIdent + ORM_FILE_EXT), [OrmJoinLines(VIntf)]);
        One(TPath.Combine(pCodeDir, ORM_PAS_PREFIX + VIdent + ORM_FILE_EXT), [OrmJoinLines(VImpl)]);
      end;
      for var VServer in [True, False] do
      begin
        var VDir: string := if VServer then pServerDir else pClientDir;
        if VDir = '' then
          Continue;
        var VForms: TArray<string> := nil;
        for var VFat in [True, False] do
        begin
          VGen.FatServices := VFat;
          VImpl.Clear;
          if VServer then
            VGen.GenerateNewServerObject(VTable, VImpl)  // dl:ok query-in-loop@1439 -- REVIEWED 2026-12-02 v165 ORMT-B: one generator load per table is the plan itself (PlanUpdateOrm does the same); adopt-regions runs once per redo, not per keystroke
          else
            VGen.GenerateNewClientObject(VTable, VImpl);  // dl:ok query-in-loop@9066 -- REVIEWED 2026-12-02 v165 ORMT-B: one generator load per table is the plan itself (PlanUpdateOrm does the same); adopt-regions runs once per redo, not per keystroke
          VForms := VForms + [OrmJoinLines(VImpl)];
        end;
        VGen.FatServices := False;
        One(TPath.Combine(VDir, ORM_PAS_PREFIX + VIdent + IfThen(VServer, '_SERVER', '_CLIENT') + ORM_FILE_EXT), VForms);
      end;
    end;
    Result := VList.ToArray;
  finally
    VImpl.Free;
    VIntf.Free;
    VGen.Free;
    VList.Free;
  end;
end;

{ The adopt-regions members of one unit object of the JSON plan. }
procedure AddAdoptJson(pUnitJson: TJSONObject; const pUnit: TOrmAdoptUnit);
var
  VArray: TJSONArray;
  VItem: TJSONObject;
begin
  VArray := TJSONArray.Create;
  pUnitJson.AddPair('adopted', VArray);
  for var VAdopt in pUnit.Adopted do
  begin
    VItem := TJSONObject.Create;
    VArray.AddElement(VItem);
    VItem.AddPair('id', VAdopt.Id);
    VItem.AddPair('member', VAdopt.Member);
    VItem.AddPair('first_line', TJSONNumber.Create(VAdopt.FirstLine));
    VItem.AddPair('last_line', TJSONNumber.Create(VAdopt.LastLine));
    VItem.AddPair('edited', TJSONBool.Create(VAdopt.Edited));
    VItem.AddPair('differing_lines', TJSONNumber.Create(VAdopt.DifferingLines));
    var VForms: TJSONArray := TJSONArray.Create;
    VItem.AddPair('legacy_forms', VForms);
    for var VName in VAdopt.LegacyForms do
      VForms.Add(VName);
  end;
  VArray := TJSONArray.Create;
  pUnitJson.AddPair('kept', VArray);
  for var VKept in pUnit.Kept do
  begin
    VItem := TJSONObject.Create;
    VArray.AddElement(VItem);
    VItem.AddPair('member', VKept.Member);
    VItem.AddPair('reason', VKept.Reason);
    VItem.AddPair('first_line', TJSONNumber.Create(VKept.FirstLine));
    VItem.AddPair('last_line', TJSONNumber.Create(VKept.LastLine));
    VItem.AddPair('differing_lines', TJSONNumber.Create(VKept.DifferingLines));
  end;
  VArray := TJSONArray.Create;
  pUnitJson.AddPair('hand_members', VArray);
  for var VName in pUnit.HandMembers do
    VArray.Add(VName);
end;

procedure ReportAdoptPlan(const pUnits: TArray<TOrmAdoptUnit>; pApply, pBackup, pJson: Boolean; pSkipped, pOut: TStrings;
  const pRunDir: string);
var
  VPlan: TArray<TOrmFileChange>;
  VCounts: array [TOrmChangeKind] of Integer;
  VAdopted, VKept, VWritten: Integer;
  VRoot: TJSONObject;
  VUnits: TJSONArray;
  VRun: TOrmRunInfo;
begin
  VPlan := nil;
  VCounts[ockNew] := 0;
  VCounts[ockChanged] := 0;
  VCounts[ockUnchanged] := 0;
  VAdopted := 0;
  VKept := 0;
  for var VUnit in pUnits do
  begin
    VPlan := VPlan + [VUnit.Change];
    Inc(VCounts[VUnit.Change.Kind]);
    Inc(VAdopted, Length(VUnit.Adopted));
    Inc(VKept, Length(VUnit.Kept));
  end;
  VRun := Default(TOrmRunInfo);
  VWritten := if pApply then ApplyOrmChangesRun(VPlan, pBackup, pRunDir, SUB_ADOPT, VRun) else 0;
  if pJson then
  begin
    VRoot := OrmPlanJson(SUB_ADOPT, pApply, VPlan, pSkipped, VWritten);
    try
      VUnits := VRoot.GetValue('units') as TJSONArray;
      for var VIndex := 0 to High(pUnits) do
        AddAdoptJson(VUnits.Items[VIndex] as TJSONObject, pUnits[VIndex]);
      (VRoot.GetValue('summary') as TJSONObject).AddPair('adopted', TJSONNumber.Create(VAdopted));
      (VRoot.GetValue('summary') as TJSONObject).AddPair('kept', TJSONNumber.Create(VKept));
      AddOrmRunJson(VRoot, VRun);
      pOut.Add(VRoot.ToJSON);
    finally
      VRoot.Free;
    end;
    Exit;
  end;
  for var VUnit in pUnits do
  begin
    pOut.Add(KIND_WORD[VUnit.Change.Kind] + ' ' + VUnit.Change.FileName);
    for var VAdopt in VUnit.Adopted do
      pOut.Add(Format('  adopt %s: lines %d-%d (%d line(s))%s', [VAdopt.Id, VAdopt.FirstLine, VAdopt.LastLine,
        VAdopt.LastLine - VAdopt.FirstLine + 1, if VAdopt.Edited then Format(', hand-edited: %d line(s) the generator ' +
        'does not write; the marker carries the generated hash', [VAdopt.DifferingLines])
        else if VAdopt.LegacyForms <> nil then '; legacy forms: ' + string.Join(', ', VAdopt.LegacyForms) else '']));
    for var VKeep in VUnit.Kept do
      pOut.Add(Format('  keep %s: %s (lines %d-%d)', [VKeep.Member, VKeep.Reason, VKeep.FirstLine, VKeep.LastLine]));
    if VUnit.HandMembers <> nil then
      pOut.Add(Format('  hand members: %d (not written by the generator, left unmarked)', [Length(VUnit.HandMembers)]));
  end;
  for var VLine in pSkipped do
    pOut.Add('skipped ' + VLine);
  if not pApply then
    for var VChange in VPlan do
      if VChange.Kind <> ockUnchanged then
        for var VLine in OrmSplitLines(OrmChangeDiff(VChange)) do
          pOut.Add(VLine);
  pOut.Add(Format('repo %s: %d new, %d changed, %d unchanged, %d skipped; %d region(s) to adopt, %d member(s) kept; %s',
    [SUB_ADOPT, VCounts[ockNew], VCounts[ockChanged], VCounts[ockUnchanged], pSkipped.Count, VAdopted, VKept,
    if pApply then Format('%d written', [VWritten]) else 'dry run']));
  AddOrmRunLine(VRun, pOut);
end;

end.
