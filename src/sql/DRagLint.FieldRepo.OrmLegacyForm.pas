unit DRagLint.FieldRepo.OrmLegacyForm;

(* drag-lint 1.65 -- lane ORMT-T3 (ORM redo T3, OrmLegacyForm): the named ways a member written by an OLDER ORM
  generator (TableTools, the first DL ports) differs from what today's generator writes without differing in what it
  does. repo adopt-regions compares a member strictly first (whitespace aside); only when that fails does it compare
  the two OrmLegacyCompareForm texts, and it adopts the member when those are equal, naming the forms it needed.

  Each form is a fixed rewrite applied to BOTH sides, never a similarity score:
    autodoc-lines            drag-lint autodoc doc lines (a <!-- drag-lint:auto ... --> element with its continuation
                             lines; an emptied <remarks> pair) are not compared; a hand doc line still is.
    identifier-case          identifiers and keywords compare upper case (Pascal ignores their case); string literals
                             and comments keep theirs.
    param-p-prefix           a parameter pX compares as X (ThreadStorage = pThreadStorage, Obj = pObj) -- not when X
                             is also another identifier in the parameter's scope.
    end-tail-comment         a '// procedure', '// function', '// try', ... comment right behind 'end' on its line.
    dataservice-field-names  the data-service fields QRYLoad / QRYSave / CmdNextID = FQryLoad / FQrySave / FCmdNextID
                             -- not when the member names both forms.
    inject-attribute         [Spring.Container.Common.Inject] = [Inject] = [InjectAttribute] (Spring4D's InjectAttribute).

  Anything else -- a statement, an argument, a string, a hand comment, a hand doc line -- stays a difference, so a
  hand-edited member is still kept. *)

interface

type
  /// <summary>One named equivalence between a legacy-generated member and today's generator.</summary>
  /// <remarks>Declaration order = report order (OrmLegacyFormNames).</remarks>
  TOrmLegacyForm = (olfAutoDocLines, olfIdentifierCase, olfParamPrefix, olfEndTailComment, olfDataServiceFields,
    olfInjectAttribute);

  /// <summary>A set of legacy forms.</summary>
  TOrmLegacyForms = set of TOrmLegacyForm;

const
  /// <summary>Every legacy form.</summary>
  ORM_LEGACY_ALL: TOrmLegacyForms = [Low(TOrmLegacyForm) .. High(TOrmLegacyForm)];

  /// <summary>The report name of each legacy form (text output and --json legacy_forms).</summary>
  ORM_LEGACY_FORM_NAMES: array [TOrmLegacyForm] of string = ('autodoc-lines', 'identifier-case', 'param-p-prefix',
    'end-tail-comment', 'dataservice-field-names', 'inject-attribute');

/// <summary>True when an existing member equals a generated one under the legacy forms.</summary>
/// <param name="pExisting">The member in the unit (same preparation as for OrmLegacyCompareForm).</param>
/// <param name="pGenerated">The same member as the generator writes it.</param>
/// <param name="pNeeded">Receives the forms the match needs: those without which the two texts differ, in
/// declaration order; [] when the result is False.</param>
/// <returns>True when OrmLegacyCompareForm of both under ORM_LEGACY_ALL is equal.</returns>
function OrmLegacyMatch(const pExisting, pGenerated: string; out pNeeded: TOrmLegacyForms): Boolean;

/// <summary>The report names of a set of legacy forms.</summary>
/// <param name="pForms">The forms.</param>
/// <returns>ORM_LEGACY_FORM_NAMES of each, in declaration order; empty for [].</returns>
function OrmLegacyFormNames(pForms: TOrmLegacyForms): TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  System.Math,
  System.Generics.Collections,
  DRagLint.FieldRepo.HandlersRegions;

const
  AUTO_TAG = '<!-- drag-lint:auto';
  DOC_PREFIX = '///';
  REMARKS_OPEN = '<remarks>';
  REMARKS_CLOSE = '</remarks>';
  { the words an older generator wrote behind 'end' }
  END_TAIL_WORDS: array [0 .. 13] of string = ('procedure', 'function', 'constructor', 'destructor', 'try',
    'try/except', 'try/finally', 'else', 'if', 'begin', 'case', 'for', 'while', 'with');
  ROUTINE_WORDS: array [0 .. 4] of string = ('PROCEDURE', 'FUNCTION', 'CONSTRUCTOR', 'DESTRUCTOR', 'OPERATOR');
  PARAM_MODIFIERS: array [0 .. 3] of string = ('CONST', 'VAR', 'OUT', 'CONSTREF');
  INJECT_SPELLINGS: array [0 .. 3] of string = ('INJECT', 'INJECTATTRIBUTE', 'SPRING.CONTAINER.COMMON.INJECT',
    'SPRING.CONTAINER.COMMON.INJECTATTRIBUTE');
  INJECT_FORM = 'INJECT';
  { today's field name, the legacy one }
  FIELD_PAIRS: array [0 .. 2, 0 .. 1] of string = (('FQRYLOAD', 'QRYLOAD'), ('FQRYSAVE', 'QRYSAVE'),
    ('FCMDNEXTID', 'CMDNEXTID'));

type
  TTokenKind = (tkIdent, tkSymbol, tkString, tkComment);

  TToken = record
    Kind: TTokenKind;
    Text: string;
    Upper: string;
    { a line end lies between the previous token and this one }
    LineBreakBefore: Boolean;
    { dropped by a form }
    Dropped: Boolean;
  end;

{ The doc text of a '///' line (behind the slashes, trimmed); False for any other line. }
function DocText(const pLine: string; out pText: string): Boolean;
var
  VTrim: string;
begin
  VTrim := pLine.Trim;
  Result := VTrim.StartsWith(DOC_PREFIX);
  pText := if Result then VTrim.Substring(Length(DOC_PREFIX)).Trim else '';
end;

{ The tag name of a doc text that opens an element ('returns' for '<returns>..'); '' for any other text. }
function OpenTag(const pText: string): string;
var
  VLen: Integer;
begin
  Result := '';
  if not pText.StartsWith('<') or pText.StartsWith('<!') or pText.StartsWith('</') then
    Exit;
  VLen := 1;
  while (VLen < pText.Length) and pText.Chars[VLen].IsLetter do
    Inc(VLen);
  Result := pText.Substring(1, VLen - 1);
end;

{ The index after the autodoc doc line at pIndex (text pDoc) and its continuation lines. }
function SkipAutoDoc(const pLines: TList<string>; pIndex: Integer; const pDoc: string): Integer;
var
  VTag, VNext: string;
begin
  VTag := OpenTag(pDoc);
  Result := pIndex + 1;
  if VTag = '' then
  begin
    { autodoc text: its continuation lines, up to the next tag }
    while (Result < pLines.Count) and DocText(pLines[Result], VNext) and not VNext.StartsWith('<') do
      Inc(Result);
    Exit;
  end;
  { an element: up to the line that closes it }
  if pDoc.Contains('</' + VTag + '>') then
    Exit;
  while (Result < pLines.Count) and DocText(pLines[Result], VNext) do
  begin
    Inc(Result);
    if VNext.Contains('</' + VTag + '>') then
      Break;
  end;
end;

{ autodoc-lines: the lines without the autodoc elements and the <remarks> pairs they leave empty. }
function WithoutAutoDoc(const pText: string): string;
var
  VLines, VKept: TList<string>;
  VIndex: Integer;
  VDoc, VNext: string;
begin
  VLines := TList<string>.Create;
  VKept := TList<string>.Create;
  try
    VLines.AddRange(pText.Split([#10]));
    VIndex := 0;
    while VIndex < VLines.Count do
    begin
      if DocText(VLines[VIndex], VDoc) and VDoc.Contains(AUTO_TAG) then
      begin
        VIndex := SkipAutoDoc(VLines, VIndex, VDoc);
        Continue;
      end;
      VKept.Add(VLines[VIndex]);
      Inc(VIndex);
    end;
    VIndex := 0;
    while VIndex < VKept.Count - 1 do
      if DocText(VKept[VIndex], VDoc) and (VDoc = REMARKS_OPEN) and DocText(VKept[VIndex + 1], VNext) and (VNext = REMARKS_CLOSE) then
        VKept.DeleteRange(VIndex, 2)
      else
        Inc(VIndex);
    Result := string.Join(#10, VKept.ToArray);
  finally
    VKept.Free;
    VLines.Free;
  end;
end;

{ The tokens of a text: identifiers, one symbol per other code character, comments, strings and directives whole. }
function Tokenize(const pText: string): TArray<TToken>;
var
  VScan: TPasScan;
  VList: TList<TToken>;
  VPos, VSpan, VStart: Integer;
  VBreak: Boolean;
  VToken: TToken;

  procedure Add(pKind: TTokenKind; const pPiece: string);
  begin
    VToken := Default(TToken);
    VToken.Kind := pKind;
    VToken.Text := pPiece;
    VToken.Upper := if pKind = tkIdent then pPiece.ToUpper else pPiece;
    VToken.LineBreakBefore := VBreak;
    VList.Add(VToken);
    VBreak := False;
  end;

begin
  VScan := ScanPascal(pText);
  VList := TList<TToken>.Create;
  try
    VPos := 1;
    VSpan := 0;
    VBreak := False;
    while VPos <= Length(pText) do
    begin
      if (VSpan <= High(VScan.Spans)) and (VScan.Spans[VSpan].First = VPos) then
      begin
        VStart := VScan.Spans[VSpan].First;
        VPos := VScan.Spans[VSpan].Last;
        Inc(VSpan);
        Add(if CharInSet(pText[VStart], ['''', '#']) then tkString else tkComment, Copy(pText, VStart, VPos - VStart));
        Continue;
      end;
      if pText[VPos] = #10 then
        VBreak := True;
      if pText[VPos].IsWhiteSpace then
      begin
        Inc(VPos);
        Continue;
      end;
      if pText[VPos].IsLetter or (pText[VPos] = '_') then
      begin
        VStart := VPos;
        while (VPos <= Length(pText)) and (pText[VPos].IsLetterOrDigit or (pText[VPos] = '_')) do
          Inc(VPos);
        Add(tkIdent, Copy(pText, VStart, VPos - VStart));
        Continue;
      end;
      Add(tkSymbol, pText[VPos]);
      Inc(VPos);
    end;
    Result := VList.ToArray;
  finally
    VList.Free;
  end;
end;

{ Index of the next token that is not dropped, from pFrom on; Length(pTokens) when none. }
function NextLive(const pTokens: TArray<TToken>; pFrom: Integer): Integer;
begin
  Result := pFrom;
  while (Result <= High(pTokens)) and pTokens[Result].Dropped do
    Inc(Result);
end;

{ end-tail-comment }
procedure DropEndTails(var pTokens: TArray<TToken>);
var
  VWord: string;
  VPrev: Integer;
begin
  for var VIndex := 1 to High(pTokens) do
  begin
    if (pTokens[VIndex].Kind <> tkComment) or pTokens[VIndex].LineBreakBefore or not pTokens[VIndex].Text.StartsWith('//') then
      Continue;
    VWord := pTokens[VIndex].Text.Substring(2).Trim;
    if not MatchText(VWord, END_TAIL_WORDS) then
      Continue;
    VPrev := VIndex - 1;
    if (pTokens[VPrev].Kind = tkSymbol) and (pTokens[VPrev].Text = ';') and (VPrev > 0) and not pTokens[VPrev].LineBreakBefore then
      Dec(VPrev);
    if (pTokens[VPrev].Kind = tkIdent) and (pTokens[VPrev].Upper = 'END') then
      pTokens[VIndex].Dropped := True;
  end;
end;

{ inject-attribute: '[' dotted name ']' spelling Spring4D's InjectAttribute becomes '[' INJECT ']'. }
procedure UnifyInject(var pTokens: TArray<TToken>);
var
  VClose: Integer;
  VName: string;
begin
  for var VIndex := 0 to High(pTokens) do
  begin
    if (pTokens[VIndex].Kind <> tkSymbol) or (pTokens[VIndex].Text <> '[') then
      Continue;
    if (VIndex > 0) and ((pTokens[VIndex - 1].Kind = tkIdent) or MatchStr(pTokens[VIndex - 1].Text, [']', ')'])) then
      Continue;  // an index, not an attribute
    VName := '';
    VClose := VIndex + 1;
    while (VClose <= High(pTokens)) and ((pTokens[VClose].Kind = tkIdent) or (pTokens[VClose].Text = '.')) do
    begin
      VName := VName + pTokens[VClose].Upper;  // dl:ok concat-in-loop@ec2f -- REVIEWED 2026-12-02 ORMT-T3: builds one attribute name of a few tokens ([Spring.Container.Common.Inject]); bounded, not O(n^2) in practice
      Inc(VClose);
    end;
    if (VClose > High(pTokens)) or (pTokens[VClose].Text <> ']') or not MatchStr(VName, INJECT_SPELLINGS) then
      Continue;
    pTokens[VIndex + 1].Text := INJECT_FORM;
    pTokens[VIndex + 1].Upper := INJECT_FORM;
    for var VDrop := VIndex + 2 to VClose - 1 do
      pTokens[VDrop].Dropped := True;
  end;
end;

{ dataservice-field-names: today's names become the legacy ones unless the member holds both. }
procedure UnifyFields(var pTokens: TArray<TToken>);
var
  VNew, VOld: Boolean;
begin
  for var VPair := Low(FIELD_PAIRS) to High(FIELD_PAIRS) do
  begin
    VNew := False;
    VOld := False;
    for var VToken in pTokens do
      if VToken.Kind = tkIdent then
      begin
        VNew := VNew or (VToken.Upper = FIELD_PAIRS[VPair, 0]);
        VOld := VOld or (VToken.Upper = FIELD_PAIRS[VPair, 1]);
      end;
    if VNew and VOld then
      Continue;
    for var VIndex := 0 to High(pTokens) do
      if (pTokens[VIndex].Kind = tkIdent) and (pTokens[VIndex].Upper = FIELD_PAIRS[VPair, 0]) then
      begin
        pTokens[VIndex].Text := FIELD_PAIRS[VPair, 1];
        pTokens[VIndex].Upper := FIELD_PAIRS[VPair, 1];
      end;
  end;
end;

{ The parameter-name tokens of the list that opens at pOpen ('('); pClose receives the matching ')' (High + 1 when
  the list does not close). }
function ParamNames(const pTokens: TArray<TToken>; pOpen: Integer; out pClose: Integer): TArray<Integer>;
var
  VDepth: Integer;
  VExpectName: Boolean;
begin
  Result := nil;
  VDepth := 0;
  VExpectName := True;
  pClose := pOpen;
  while pClose <= High(pTokens) do
  begin
    var VText: string := pTokens[pClose].Text;
    if pTokens[pClose].Kind = tkSymbol then
    begin
      if MatchStr(VText, ['(', '[']) then
        Inc(VDepth)
      else if MatchStr(VText, [')', ']']) then
      begin
        Dec(VDepth);
        if VDepth = 0 then
          Exit;
      end
      else if VDepth = 1 then
        if VText = ';' then
          VExpectName := True
        else if MatchStr(VText, [':', '=']) then
          VExpectName := False;
    end
    else if (pTokens[pClose].Kind = tkIdent) and (VDepth = 1) and VExpectName and not MatchStr(pTokens[pClose].Upper, PARAM_MODIFIERS) then
      Result := Result + [pClose];
    Inc(pClose);
  end;
end;

{ The parameter lists of the routine headers of a member: each list's name tokens and its token range. }
procedure FindParamLists(const pTokens: TArray<TToken>; pLists: TList<TArray<Integer>>; pRanges: TList<TPair<Integer, Integer>>);
var
  VIndex, VOpen, VClose: Integer;
begin
  VIndex := 0;  // dl:ok index-possibly-out-of-range@5ebd -- REVIEWED 2026-12-02 ORMT-T3: VIndex starts at 0 and only grows; the while condition VIndex <= High(pTokens) bounds the access at 367
  while VIndex <= High(pTokens) do
  begin
    if (pTokens[VIndex].Kind = tkIdent) and MatchStr(pTokens[VIndex].Upper, ROUTINE_WORDS) then
    begin
      VOpen := VIndex + 1;
      while (VOpen <= High(pTokens)) and ((pTokens[VOpen].Kind = tkIdent) or MatchStr(pTokens[VOpen].Text, ['.', '<', '>', ','])) do
        Inc(VOpen);
      if (VOpen <= High(pTokens)) and (pTokens[VOpen].Text = '(') then
      begin
        pLists.Add(ParamNames(pTokens, VOpen, VClose));
        pRanges.Add(TPair<Integer, Integer>.Create(VOpen, VClose));
        VIndex := VClose;
      end;
    end;
    Inc(VIndex);
  end;
end;

{ True when the identifier is pX: 'p' then an upper-case letter. }
function IsPrefixed(const pName: string): Boolean;
begin
  Result := (pName.Length > 1) and (pName.Chars[0] = 'p') and pName.Chars[1].IsUpper;
end;

{ Index of the ';' that ends the first routine header (the first ';' outside brackets); High + 1 when none. }
function HeaderEnd(const pTokens: TArray<TToken>): Integer;
var
  VDepth: Integer;
begin
  VDepth := 0;
  Result := 0;
  while Result <= High(pTokens) do
  begin
    if pTokens[Result].Kind = tkSymbol then
      if MatchStr(pTokens[Result].Text, ['(', '[']) then
        Inc(VDepth)
      else if MatchStr(pTokens[Result].Text, [')', ']']) then
        Dec(VDepth)
      else if (pTokens[Result].Text = ';') and (VDepth = 0) then
        Exit;
    Inc(Result);
  end;
end;

{ param-p-prefix: pX becomes X in its scope (the whole member for a routine, the parameter list for a declaration),
  unless X is another identifier of that scope. }
procedure UnprefixParams(var pTokens: TArray<TToken>);
var
  VLists: TList<TArray<Integer>>;
  VRanges: TList<TPair<Integer, Integer>>;
  VRoutine: Boolean;
  VFirst, VLast: Integer;
  VDeclared: TArray<Integer>;
  VBase, VName: string;
  VClash: Boolean;
begin
  VFirst := NextLive(pTokens, 0);
  if VFirst > High(pTokens) then
    Exit;
  VRoutine := MatchStr(pTokens[VFirst].Upper, ROUTINE_WORDS) or ((pTokens[VFirst].Upper = 'CLASS') and
    (VFirst < High(pTokens)) and MatchStr(pTokens[VFirst + 1].Upper, ROUTINE_WORDS));
  VLists := TList<TArray<Integer>>.Create;
  VRanges := TList<TPair<Integer, Integer>>.Create;
  try
    FindParamLists(pTokens, VLists, VRanges);
    for var VList := 0 to VLists.Count - 1 do
    begin
      if VRoutine then
      begin
        { only the routine's own header list (it opens before the header's ';'); nested headers are skipped }
        if (VList > 0) or (VRanges[VList].Key > HeaderEnd(pTokens)) then
          Break;
        VFirst := 0;
        VLast := High(pTokens);
      end
      else
      begin
        VFirst := VRanges[VList].Key;
        VLast := VRanges[VList].Value;
      end;
      VDeclared := VLists[VList];
      for var VParam in VDeclared do
      begin
        VName := pTokens[VParam].Text;
        if not IsPrefixed(VName) then
          Continue;
        VBase := VName.Substring(1).ToUpper;
        VClash := False;
        for var VIndex := VFirst to Min(VLast, High(pTokens)) do
          if (pTokens[VIndex].Kind = tkIdent) and (pTokens[VIndex].Upper = VBase) then
            VClash := True;
        if VClash then
          Continue;
        for var VIndex := VFirst to Min(VLast, High(pTokens)) do
          if (pTokens[VIndex].Kind = tkIdent) and (pTokens[VIndex].Upper = VName.ToUpper) then
          begin
            pTokens[VIndex].Text := VName.Substring(1);
            pTokens[VIndex].Upper := VBase;
          end;
      end;
    end;
  finally
    VRanges.Free;
    VLists.Free;
  end;
end;

{ The comparison text of one member under a set of legacy forms: the member as adopt-regions compares it (nested
  regions masked, autodoc BEGIN..END blocks dropped, GUIDs masked) with the forms applied and every whitespace
  character removed; [] gives the member without its whitespace. Pure. ScanPascal tells comments, strings and
  directives apart, so identifier-case and the renames never touch a string or a comment. }
function OrmLegacyCompareForm(const pMember: string; pForms: TOrmLegacyForms): string;
var
  VTokens: TArray<TToken>;
  VBuilder: TStringBuilder;
  VPiece: string;
begin
  VTokens := Tokenize(if olfAutoDocLines in pForms then WithoutAutoDoc(pMember) else pMember);
  if olfEndTailComment in pForms then
    DropEndTails(VTokens);
  if olfInjectAttribute in pForms then
    UnifyInject(VTokens);
  if olfParamPrefix in pForms then
    UnprefixParams(VTokens);
  if olfDataServiceFields in pForms then
    UnifyFields(VTokens);
  VBuilder := TStringBuilder.Create;
  try
    for var VToken in VTokens do
    begin
      if VToken.Dropped then
        Continue;
      VPiece := if (VToken.Kind = tkIdent) and (olfIdentifierCase in pForms) then VToken.Upper else VToken.Text;
      for var VChar in VPiece do
        if not VChar.IsWhiteSpace then
          VBuilder.Append(VChar);
      { two identifiers in a row stay apart: 'END' + 'ELSE' is not 'ENDELSE' }
      VBuilder.Append(' ');
    end;
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
end;

function OrmLegacyMatch(const pExisting, pGenerated: string; out pNeeded: TOrmLegacyForms): Boolean;
begin
  pNeeded := [];
  Result := OrmLegacyCompareForm(pExisting, ORM_LEGACY_ALL) = OrmLegacyCompareForm(pGenerated, ORM_LEGACY_ALL);
  if not Result then
    Exit;
  for var VForm := Low(TOrmLegacyForm) to High(TOrmLegacyForm) do
    if OrmLegacyCompareForm(pExisting, ORM_LEGACY_ALL - [VForm]) <> OrmLegacyCompareForm(pGenerated, ORM_LEGACY_ALL - [VForm]) then
      Include(pNeeded, VForm);
end;

function OrmLegacyFormNames(pForms: TOrmLegacyForms): TArray<string>;
begin
  Result := nil;
  for var VForm := Low(TOrmLegacyForm) to High(TOrmLegacyForm) do
    if VForm in pForms then
      Result := Result + [ORM_LEGACY_FORM_NAMES[VForm]];
end;

end.
