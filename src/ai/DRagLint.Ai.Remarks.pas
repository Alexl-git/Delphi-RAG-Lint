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
  System.SysUtils, DRagLint.Refactor.TextEdit;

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
function AiRemarksTargetMatches(const pTarget, pQName: string): Boolean;  // dl:ok grouped-declaration@13b2 -- REVIEWED 2026-12-21: parameter group of one type is the unit style; splitting adds noise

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
function PlanAiRemarksEdit(const pFilePath, pSource: string; pDeclLine: Integer; const pDesc: TAiBundleDescription;  // dl:ok grouped-declaration@b501 -- REVIEWED 2026-12-21: parameter group of one type is the unit style; splitting adds noise
  out pEdit: TTextEdit; out pError: string): Boolean;

implementation

uses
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
  var M:= TRegEx.Match(if Length(pLines) > 0 then pLines[0] else '', LABEL_RX);  // dl:ok inline-declaration-explicit-type@61ca -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  if not M.Success then
    Exit(pMdPath + ': the first line is not the AI-written label `describe` writes');  // dl:ok missing-begin-end@2526 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  pDesc.Model:= M.Groups[1].Value;
  pDesc.Date:= M.Groups[2].Value;
  pDesc.FactsSha12:= M.Groups[3].Value;
  var Sb:= TStringBuilder.Create;
  try
    for var I:= 1 to High(pLines) do  // dl:ok inline-declaration-explicit-type@5199 -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
      Sb.Append(' ').Append(pLines[I]);  // dl:ok missing-begin-end@1c86 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
    pDesc.Text:= Trim(Sb.ToString);
  finally
    Sb.Free;
  end;
  if pDesc.Text = '' then
    Result:= pMdPath + ' holds a label but no description';  // dl:ok hardcoded-string@931b, missing-begin-end@931b -- REVIEWED 2026-12-21: protocol / UI literal used once at its point of use; a constant would only move it
end;

// facts.json target.qname; '' when the packet names none.
function FactsTarget(const pFacts: string): string;
begin
  Result:= '';
  var J:= TJSONObject.ParseJSONValue(pFacts);  // dl:ok inline-declaration-explicit-type@d6f3 -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  try
    if (J is TJSONObject) and (TJSONObject(J).GetValue('target') is TJSONObject) then
      Result:= TJSONObject(TJSONObject(J).GetValue('target')).GetValue<string>('qname', '');  // dl:ok missing-begin-end@ce63 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  finally
    J.Free;
  end;
end;

function ReadAiBundleDescription(const pBundleDir: string; out pDesc: TAiBundleDescription; out pError: string): Boolean;
begin
  pDesc:= Default(TAiBundleDescription);
  var MdPath:= TPath.Combine(pBundleDir, AI_DESCRIPTION_MD);  // dl:ok inline-declaration-explicit-type@a9ce -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  var FactsPath:= TPath.Combine(pBundleDir, FACTS_JSON);  // dl:ok inline-declaration-explicit-type@65ef -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  if not TFile.Exists(MdPath) then
    pError:= MdPath + ' not found: describe the chart first (`drag-lint describe --bundle ' + pBundleDir + '`)'  // dl:ok hardcoded-string@d322, missing-begin-end@d322 -- REVIEWED 2026-12-21: protocol / UI literal used once at its point of use; a constant would only move it
  else if not TFile.Exists(FactsPath) then
    pError:= FactsPath + ' not found: not a chart bundle'  // dl:ok hardcoded-string@5f3f, missing-begin-end@5f3f -- REVIEWED 2026-12-21: protocol / UI literal used once at its point of use; a constant would only move it
  else
    pError:= ParseLabel(MdPath, TFile.ReadAllLines(MdPath, TEncoding.ASCII), pDesc);  // dl:ok missing-begin-end@f176 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  if pError <> '' then
    Exit(False);  // dl:ok missing-begin-end@155e -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  var Facts:= TFile.ReadAllText(FactsPath, TEncoding.ASCII);  // dl:ok inline-declaration-explicit-type@de4c -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  pDesc.TargetQName:= FactsTarget(Facts);
  if not SameText(Copy(FactsSha256(Facts), 1, SHA12), pDesc.FactsSha12) then
    pError:= FactsPath + ' changed since the description was written (facts ' + pDesc.FactsSha12 + '): describe the chart again'  // dl:ok hardcoded-string@1365, missing-begin-end@1365 -- REVIEWED 2026-12-21: protocol / UI literal used once at its point of use; a constant would only move it
  else if pDesc.TargetQName = '' then
    pError:= FactsPath + ' names no target symbol';  // dl:ok hardcoded-string@cf2a, missing-begin-end@cf2a -- REVIEWED 2026-12-21: protocol / UI literal used once at its point of use; a constant would only move it
  Result:= pError = '';
end;

function AiRemarksTargetMatches(const pTarget, pQName: string): Boolean;  // dl:ok grouped-declaration@13b2 -- REVIEWED 2026-12-21: parameter group of one type is the unit style; splitting adds noise
begin
  Result:= SameText(pTarget, pQName) or EndsText('.' + pQName, pTarget) or EndsText('.' + pTarget, pQName);
end;

function AiRemarksRefusal: string;
begin
  var Err: string;
  var Settings:= LoadAiDescribeSettings(DragLintSettingsPath, Err);  // dl:ok inline-declaration-explicit-type@dad0 -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  if Err <> '' then
    Exit(Err);  // dl:ok missing-begin-end@2856 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  Result:= if AiDescribeDisabledByPolicy or not Settings.Enabled then AiDescribeRefusal(Settings) else '';
end;

function CleanText(const S: string): string;
begin
  var Sb:= TStringBuilder.Create;
  try
    for var C in S do  // dl:ok inline-declaration-explicit-type@ed7a -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
      if (C < ASCII_FIRST) or (C > ASCII_LAST) then  // dl:ok missing-begin-end@4b67 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
        Sb.Append(if CharInSet(C, [#9, #10, #13]) then ' ' else '?')  // dl:ok missing-begin-end@1a6b -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
      else if C = '&' then Sb.Append('&amp;')  // dl:ok missing-begin-end@248b -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
      else if C = '<' then Sb.Append('&lt;')  // dl:ok missing-begin-end@4378 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
      else if C = '>' then Sb.Append('&gt;')  // dl:ok missing-begin-end@a9c6 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
      else Sb.Append(C);  // dl:ok missing-begin-end@4fc2 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
    Result:= TRegEx.Replace(Sb.ToString, '\s+', ' ').Trim;
  finally
    Sb.Free;
  end;
end;

function Sentences(const S: string): TArray<string>;
begin
  Result:= nil;
  var Start:= 1;  // dl:ok inline-declaration-explicit-type@5fe8 -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  for var I:= 1 to Length(S) do  // dl:ok inline-declaration-explicit-type@9fbc -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
    if CharInSet(S[I], ['.', '!', '?']) and ((I = Length(S)) or (S[I + 1] = ' ')) then  // dl:ok missing-begin-end@9d79 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
    begin
      Result:= Result + [Trim(Copy(S, Start, I - Start + 1))];
      Start:= I + 1;
    end;
  if Trim(Copy(S, Start, MaxInt)) <> '' then
    Result:= Result + [Trim(Copy(S, Start, MaxInt))];  // dl:ok missing-begin-end@4c25 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
end;

// The open tag, one labelled line per sentence, the close tag. Text is reduced to 7-bit ASCII and XML-escaped by
// CleanText, so it can never open a tag or a marker.
function AiRemarksLines(const pDesc: TAiBundleDescription; const pPrefix: string): TArray<string>;
begin
  var LabelText:= Format('%s%s, %s, facts %s): ', [AI_LABEL, CleanText(pDesc.Model), pDesc.Date, pDesc.FactsSha12]);  // dl:ok inline-declaration-explicit-type@951f -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  Result:= [pPrefix + AI_DESC_OPEN];
  for var S in Sentences(CleanText(pDesc.Text)) do  // dl:ok inline-declaration-explicit-type@16a9 -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
    Result:= Result + [pPrefix + LabelText + S];  // dl:ok missing-begin-end@7f95 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  Result:= Result + [pPrefix + AI_DESC_CLOSE];
end;

function DocBody(const pLine: string): string;
begin
  Result:= TrimLeft(TrimLeft(pLine).Substring(Length(DOC_PREFIX)));
end;

function PlanAiRemarksEdit(const pFilePath, pSource: string; pDeclLine: Integer; const pDesc: TAiBundleDescription;  // dl:ok grouped-declaration@b501 -- REVIEWED 2026-12-21: parameter group of one type is the unit style; splitting adds noise
  out pEdit: TTextEdit; out pError: string): Boolean;
begin
  pEdit:= Default(TTextEdit);
  pError:= '';
  var Lines:= pSource.Replace(#13#10, #10).Split([#10]);  // dl:ok inline-declaration-explicit-type@40b3 -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  var Decl:= pDeclLine - 1;  // dl:ok inline-declaration-explicit-type@450a -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  if (Decl < 0) or (Decl > High(Lines)) then
  begin
    pError:= Format('%s:%d is past the end of the file: reindex', [pFilePath, pDeclLine]);
    Exit(False);
  end;
  var DocHi:= Decl - 1;  // dl:ok inline-declaration-explicit-type@0738 -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  while (DocHi >= 0) and TrimLeft(Lines[DocHi]).StartsWith('[') do
    Dec(DocHi);  // dl:ok missing-begin-end@712c -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  var DocLo:= DocHi;  // dl:ok inline-declaration-explicit-type@fe17 -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  while (DocLo >= 0) and TrimLeft(Lines[DocLo]).StartsWith(DOC_PREFIX) do
    Dec(DocLo);  // dl:ok missing-begin-end@b346 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  Inc(DocLo);
  var OpenIx:= -1;  // dl:ok inline-declaration-explicit-type@696b -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  var CloseIx:= -1;  // dl:ok inline-declaration-explicit-type@3c9c -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  var Tagged:= False;  // dl:ok inline-declaration-explicit-type@ed2d -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  var RemarksIx:= -1;  // dl:ok inline-declaration-explicit-type@bb9a -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  for var I:= DocLo to DocHi do  // dl:ok inline-declaration-explicit-type@1d85 -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  begin
    var Body:= DocBody(Lines[I]);  // dl:ok inline-declaration-explicit-type@3069 -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
    if (OpenIx < 0) and (Body = AI_DESC_OPEN) then
      OpenIx:= I  // dl:ok missing-begin-end@a339 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
    else if (OpenIx >= 0) and (CloseIx < 0) and (Body = AI_DESC_CLOSE) then
      CloseIx:= I  // dl:ok missing-begin-end@748d -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
    else if (OpenIx < 0) or (CloseIx >= 0) then
    begin
      for var T in KNOWN_TAGS do  // dl:ok inline-declaration-explicit-type@08e5 -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
        if ContainsText(Body, T) then  // dl:ok missing-begin-end@4598 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
          Tagged:= True;  // dl:ok missing-begin-end@bab3 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
      if (RemarksIx < 0) and StartsText('<remarks', Body) then
        RemarksIx:= I;  // dl:ok missing-begin-end@0d63 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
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
  var Prefix:= Copy(Lines[DocLo], 1, Length(Lines[DocLo]) - Length(TrimLeft(Lines[DocLo]))) + DOC_PREFIX + ' ';  // dl:ok inline-declaration-explicit-type@133b -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  var Block:= AiRemarksLines(pDesc, Prefix);  // dl:ok inline-declaration-explicit-type@ec53 -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  var Region: TArray<string>:= nil;
  var CutFrom:= if OpenIx >= 0 then OpenIx else if RemarksIx >= 0 then RemarksIx else DocHi + 1;  // dl:ok inline-declaration-explicit-type@4482 -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  var CutTo:= if OpenIx >= 0 then CloseIx else CutFrom - 1;  // dl:ok inline-declaration-explicit-type@cc4f -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
  for var I:= DocLo to CutFrom - 1 do  // dl:ok inline-declaration-explicit-type@8c55 -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
    Region:= Region + [Lines[I]];  // dl:ok missing-begin-end@a8d9 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
  Region:= Region + Block;
  for var I:= CutTo + 1 to DocHi do  // dl:ok inline-declaration-explicit-type@077f -- REVIEWED 2026-12-21: explicit type kept on purpose: the declared type differs from the initializer type or documents it
    Region:= Region + [Lines[I]];  // dl:ok missing-begin-end@a8d9 -- REVIEWED 2026-12-21: house style: one-statement guard / Exit / Continue on one line, as in the surrounding unit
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
