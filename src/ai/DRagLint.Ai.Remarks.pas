unit DRagLint.Ai.Remarks;

(* `document --qname X --describe-in-remarks <bundle>` (spec 2026-12-21-ai-chart-description-design.md section 8, "AI lines
  in DocInsight"; owner Q6): copies the labelled, validated AI description of a chart bundle (description.ai.md, written
  by `describe` / `ask --describe`) into the DocInsight block of the symbol the chart is about.

  THE FORM, and why it survives autodoc. The lines sit in an element the doc engine does not model,

      /// <ai-description>
      /// AI-written (<model>, <date>, facts <sha12>): <one sentence>
      /// </ai-description>

  carry NO AUTO_MARK and sit OUTSIDE the AUTO_BEGIN..AUTO_END fence. Under the provenance contract of DRagLint.Doc.Regions
  that makes them hand text: MergeComment carries the element byte-for-byte, `document --strip` leaves it, the drift check
  never parses it. A second <remarks> was NOT used: a block with two hand-written <remarks> is skipped whole by `document
  --apply` (v210 DOCAPPLY), so its facts would never refresh. The element goes right above the block's first <remarks>
  line (where MergeComment re-emits carried elements), so the next autodoc run changes nothing.

  This writer is the only code that writes or replaces such an element, and it never calls a model: the text comes from a
  bundle that `describe` already validated. It still needs aiDescribe.enabled, like every other surface of the layer.
  Pure except ReadAiBundleDescription (reads two files). *)

interface

uses
  DRagLint.Refactor.TextEdit;

const
  /// <summary>The `document` flag that runs this writer.</summary>
  AI_REMARKS_FLAG = '--describe-in-remarks';

type
  /// <summary>The parts of a described bundle the writer needs.</summary>
  TAiBundleDescription = record
    /// <summary>The model named in the bundle's label.</summary>
    Model: string;
    /// <summary>The label date, yyyy-mm-dd.</summary>
    Date: string;
    /// <summary>The first 12 hex characters of the SHA-256 of facts.json, as the label states and facts.json still has.</summary>
    FactsSha12: string;
    /// <summary>facts.json target.qname: the symbol the chart is about.</summary>
    TargetQName: string;
    /// <summary>The validated description text (one paragraph).</summary>
    Text: string;
  end;

/// <summary>Reads description.ai.md and facts.json of a described chart bundle.</summary>
/// <param name="pBundleDir">The bundle folder.</param>
/// <param name="pDesc">Receives the label parts, the target and the text.</param>
/// <param name="pError">Receives why the bundle cannot be used; '' on success.</param>
/// <returns>True when the bundle holds a description whose label parses and whose facts hash still matches facts.json.</returns>
function ReadAiBundleDescription(const pBundleDir: string; out pDesc: TAiBundleDescription; out pError: string): Boolean;

/// <summary>Whether a bundle's target names the symbol of `--qname`.</summary>
/// <param name="pTarget">facts.json target.qname.</param>
/// <param name="pQName">The --qname value.</param>
/// <returns>True when equal (case-insensitive) or one is the other with a leading dotted qualifier.</returns>
function AiRemarksTargetMatches(const pTarget, pQName: string): Boolean;

/// <summary>Why the AI description layer refuses the writer.</summary>
/// <returns>'' when aiDescribe.enabled is true in settings.json and no policy kill switch is set; else the reason, naming
/// the setting.</returns>
/// <remarks>The writer calls no model, but it is a surface of the layer, so it obeys the same opt-in.</remarks>
function AiRemarksRefusal: string;

/// <summary>Plans the one edit that writes or replaces the AI block in the doc block above a declaration.</summary>
/// <param name="pFilePath">The source file (stored in the edit).</param>
/// <param name="pSource">The file text.</param>
/// <param name="pDeclLine">1-based line of the declaration (TSymbol.StartLine).</param>
/// <param name="pDesc">The description.</param>
/// <param name="pEdit">Receives a tekReplaceLines edit over the doc block, guarded on its first line.</param>
/// <param name="pError">Receives why nothing can be placed; '' on success.</param>
/// <returns>False when the declaration has no /// block holding a DocInsight tag, or its AI block is not closed.</returns>
/// <remarks>Only the lines of an existing AI_DESC_OPEN..AI_DESC_CLOSE element are replaced; every other line of the block
/// is kept byte-for-byte. Attribute lines between the block and the declaration are skipped.</remarks>
function PlanAiRemarksEdit(const pFilePath, pSource: string; pDeclLine: Integer; const pDesc: TAiBundleDescription;
  out pEdit: TTextEdit; out pError: string): Boolean;

implementation

uses
  System.SysUtils,
  DRagLint.Core.Encoding,
  System.IOUtils, System.JSON, System.StrUtils, System.RegularExpressions,
  DRagLint.Doc.Regions,  // dl:unit DRagLint.Doc.Regions accepted -- AI_LABEL and the element tags are the doc format this unit writes
  DRagLint.Ai.Describe,  // dl:unit DRagLint.Ai.Describe accepted -- description.ai.md is the file its describe verb writes
  DRagLint.Charts.Facts, // dl:unit DRagLint.Charts.Facts accepted -- facts.json travels with FactsSha256, which hashes it
  DRagLint.Charts.Tools;

const
  SHA12 = 12;
  ASCII_FIRST = #32;
  ASCII_LAST = #126;
  DOC_PREFIX = '///';
  KNOWN_TAGS: array[0..4] of string = ('<summary', '<remarks', '<param', '<returns', '<exception');
  LABEL_RX = '^AI-written description -- (.+?) via \S+, (\d{4}-\d{2}-\d{2}), facts ([0-9a-f]{12}), prompt ';

// The label line of description.ai.md parsed into pDesc; '' or why not.
function ParseLabel(const pMdPath: string; const pLines: TArray<string>; var pDesc: TAiBundleDescription): string;
begin
  Result:= '';
  var M:= TRegEx.Match(if Length(pLines) > 0 then pLines[0] else '', LABEL_RX);
  if not M.Success then
    Exit(pMdPath + ': the first line is not the AI-written label `describe` writes');
  pDesc.Model:= M.Groups[1].Value;
  pDesc.Date:= M.Groups[2].Value;
  pDesc.FactsSha12:= M.Groups[3].Value;
  var Sb:= TStringBuilder.Create;
  try
    for var I:= 1 to High(pLines) do
      Sb.Append(' ').Append(pLines[I]);
    pDesc.Text:= Trim(Sb.ToString);
  finally
    Sb.Free;
  end;
  if pDesc.Text = '' then
    Result:= pMdPath + ' holds a label but no description';
end;

// facts.json target.qname; '' when the packet names none.
function FactsTarget(const pFacts: string): string;
begin
  Result:= '';
  var J:= TJSONObject.ParseJSONValue(pFacts);
  try
    if (J is TJSONObject) and (TJSONObject(J).GetValue('target') is TJSONObject) then
      Result:= TJSONObject(TJSONObject(J).GetValue('target')).GetValue<string>('qname', '');
  finally
    J.Free;
  end;
end;

function ReadAiBundleDescription(const pBundleDir: string; out pDesc: TAiBundleDescription; out pError: string): Boolean;
begin
  pDesc:= Default(TAiBundleDescription);
  var MdPath:= TPath.Combine(pBundleDir, AI_DESCRIPTION_MD);
  var FactsPath:= TPath.Combine(pBundleDir, FACTS_JSON);
  if not TFile.Exists(MdPath) then
    pError:= MdPath + ' not found: describe the chart first (`drag-lint describe --bundle ' + pBundleDir + '`)'
  else if not TFile.Exists(FactsPath) then
    pError:= FactsPath + ' not found: not a chart bundle'
  else
    pError:= ParseLabel(MdPath, TSourceFile.ReadAllLines(MdPath, TEncoding.ASCII), pDesc);
  if pError <> '' then
    Exit(False);
  var Facts:= TFile.ReadAllText(FactsPath, TEncoding.ASCII);
  pDesc.TargetQName:= FactsTarget(Facts);
  if not SameText(Copy(FactsSha256(Facts), 1, SHA12), pDesc.FactsSha12) then
    pError:= FactsPath + ' changed since the description was written (facts ' + pDesc.FactsSha12 + '): describe the chart again'
  else if pDesc.TargetQName = '' then
    pError:= FactsPath + ' names no target symbol';
  Result:= pError = '';
end;

function AiRemarksTargetMatches(const pTarget, pQName: string): Boolean;
begin
  Result:= SameText(pTarget, pQName) or EndsText('.' + pQName, pTarget) or EndsText('.' + pTarget, pQName);
end;

function AiRemarksRefusal: string;
begin
  var Err: string;
  var Settings:= LoadAiDescribeSettingsCached(DragLintSettingsPath, Err);
  if Err <> '' then
    Exit(Err);
  Result:= if AiDescribeDisabledByPolicy or not Settings.Enabled then AiDescribeRefusal(Settings) else '';
end;

function CleanText(const S: string): string;
begin
  var Sb:= TStringBuilder.Create;
  try
    for var C in S do
      if (C < ASCII_FIRST) or (C > ASCII_LAST) then
        Sb.Append(if CharInSet(C, [#9, #10, #13]) then ' ' else '?')
      else if C = '&' then Sb.Append('&amp;')
      else if C = '<' then Sb.Append('&lt;')
      else if C = '>' then Sb.Append('&gt;')
      else Sb.Append(C);
    Result:= TRegEx.Replace(Sb.ToString, '\s+', ' ').Trim;
  finally
    Sb.Free;
  end;
end;

function Sentences(const S: string): TArray<string>;
begin
  Result:= nil;
  var Start:= 1;
  for var I:= 1 to Length(S) do
    if CharInSet(S[I], ['.', '!', '?']) and ((I = Length(S)) or (S[I + 1] = ' ')) then
    begin
      Result:= Result + [Trim(Copy(S, Start, I - Start + 1))];
      Start:= I + 1;
    end;
  if Trim(Copy(S, Start, MaxInt)) <> '' then
    Result:= Result + [Trim(Copy(S, Start, MaxInt))];
end;

// The open tag, one labelled line per sentence, the close tag. Text is reduced to 7-bit ASCII and XML-escaped by
// CleanText, so it can never open a tag or a marker.
function AiRemarksLines(const pDesc: TAiBundleDescription; const pPrefix: string): TArray<string>;
begin
  var LabelText:= Format('%s%s, %s, facts %s): ', [AI_LABEL, CleanText(pDesc.Model), pDesc.Date, pDesc.FactsSha12]);
  Result:= [pPrefix + AI_DESC_OPEN];
  for var S in Sentences(CleanText(pDesc.Text)) do
    Result:= Result + [pPrefix + LabelText + S];
  Result:= Result + [pPrefix + AI_DESC_CLOSE];
end;

function DocBody(const pLine: string): string;
begin
  Result:= TrimLeft(TrimLeft(pLine).Substring(Length(DOC_PREFIX)));
end;

function PlanAiRemarksEdit(const pFilePath, pSource: string; pDeclLine: Integer; const pDesc: TAiBundleDescription;
  out pEdit: TTextEdit; out pError: string): Boolean;
begin
  pEdit:= Default(TTextEdit);
  pError:= '';
  var Lines:= pSource.Replace(#13#10, #10).Split([#10]);
  var Decl:= pDeclLine - 1;
  if (Decl < 0) or (Decl > High(Lines)) then
  begin
    pError:= Format('%s:%d is past the end of the file: reindex', [pFilePath, pDeclLine]);
    Exit(False);
  end;
  var DocHi:= Decl - 1;
  while (DocHi >= 0) and TrimLeft(Lines[DocHi]).StartsWith('[') do
    Dec(DocHi);
  var DocLo:= DocHi;
  while (DocLo >= 0) and TrimLeft(Lines[DocLo]).StartsWith(DOC_PREFIX) do
    Dec(DocLo);
  Inc(DocLo);
  var OpenIx:= -1;
  var CloseIx:= -1;
  var Tagged:= False;
  var RemarksIx:= -1;
  for var I:= DocLo to DocHi do
  begin
    var Body:= DocBody(Lines[I]);
    if (OpenIx < 0) and (Body = AI_DESC_OPEN) then
      OpenIx:= I
    else if (OpenIx >= 0) and (CloseIx < 0) and (Body = AI_DESC_CLOSE) then
      CloseIx:= I
    else if (OpenIx < 0) or (CloseIx >= 0) then
    begin
      for var T in KNOWN_TAGS do
        if ContainsText(Body, T) then
          Tagged:= True;
      if (RemarksIx < 0) and StartsText('<remarks', Body) then
        RemarksIx:= I;
    end;
  end;
  if (OpenIx >= 0) and (CloseIx < 0) then
  begin
    pError:= Format('%s:%d: the %s element above the declaration is not closed; fix it by hand', [pFilePath, OpenIx + 1, AI_DESC_OPEN]);
    Exit(False);
  end;
  if not Tagged then
  begin
    pError:= Format('%s:%d has no DocInsight block to add AI lines to: run `drag-lint document --qname <name> --apply` first',
      [pFilePath, pDeclLine]);
    Exit(False);
  end;
  var Prefix:= Copy(Lines[DocLo], 1, Length(Lines[DocLo]) - Length(TrimLeft(Lines[DocLo]))) + DOC_PREFIX + ' ';
  var Block:= AiRemarksLines(pDesc, Prefix);
  var Region: TArray<string>:= nil;
  var CutFrom:= if OpenIx >= 0 then OpenIx else if RemarksIx >= 0 then RemarksIx else DocHi + 1;
  var CutTo:= if OpenIx >= 0 then CloseIx else CutFrom - 1;
  for var I:= DocLo to CutFrom - 1 do
    Region:= Region + [Lines[I]];
  Region:= Region + Block;
  for var I:= CutTo + 1 to DocHi do
    Region:= Region + [Lines[I]];
  pEdit.FilePath:= pFilePath;
  pEdit.Kind:= tekReplaceLines;
  pEdit.Line:= DocLo + 1;
  pEdit.EndLine:= DocHi + 1;
  pEdit.Text:= string.Join(#13#10, Region);
  pEdit.ExpectText:= Lines[DocLo];
  pEdit.Owner:= AI_REMARKS_FLAG;
  Result:= True;
end;

end.
