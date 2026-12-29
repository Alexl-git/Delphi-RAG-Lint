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
  /// <remarks>
  /// Declaration order = report order (OrmLegacyFormNames).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmLegacyForm.pas), DRagLint.FieldRepo.OrmLegacyForm.OrmLegacyFormNames (DRagLint.FieldRepo.OrmLegacyForm.pas), DRagLint.FieldRepo.OrmLegacyForm.OrmLegacyMatch (DRagLint.FieldRepo.OrmLegacyForm.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmLegacyForm = (olfAutoDocLines, olfIdentifierCase, olfParamPrefix, olfEndTailComment, olfDataServiceFields,
    olfInjectAttribute);

  /// <summary>A set of legacy forms.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmLegacyForm.pas), DRagLint.FieldRepo.OrmAdopt.AdoptRegionsText (DRagLint.FieldRepo.OrmAdopt.pas), DRagLint.FieldRepo.OrmLegacyForm.FormTokens (DRagLint.FieldRepo.OrmLegacyForm.pas), DRagLint.FieldRepo.OrmLegacyForm.OrmLegacyCompareForm (DRagLint.FieldRepo.OrmLegacyForm.pas), DRagLint.FieldRepo.OrmLegacyForm.TokenPiece (DRagLint.FieldRepo.OrmLegacyForm.pas) (+2 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmLegacyForms = set of TOrmLegacyForm;

const
  /// <summary>Every legacy form.</summary>
  ORM_LEGACY_ALL: TOrmLegacyForms = [Low(TOrmLegacyForm) .. High(TOrmLegacyForm)];

  /// <summary>The report name of each legacy form (text output and --json legacy_forms).</summary>
  ORM_LEGACY_FORM_NAMES: array [TOrmLegacyForm] of string = ('autodoc-lines', 'identifier-case', 'param-p-prefix',
    'end-tail-comment', 'dataservice-field-names', 'inject-attribute');

type
  /// <summary>One TableTools line form: a line the old generator wrote in some regions that today's generator writes
  /// another way (1.66 ORMT2-E).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.OrmLegacyForm.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.OrmLegacyForm</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TOrmLegacyLineForm = record
    /// <summary>The report name.</summary>
    Name: string;
    /// <summary>The region ids it applies to, comma separated.</summary>
    Ids: string;
    /// <summary>An anchored regular expression over the line upper case without whitespace; {C} = one column name of
    /// the table, {T} = the table id; a group named c must name the same column twice.</summary>
    Pattern: string;
  end;

const
  /// <summary>The TableTools line forms update-orm accepts as generator output in a region without a hash.</summary>
  /// <remarks>Measured on a copy of the ORM3 units, 2026-12-03 (ORMT2-E): each is a line every old unit of its kind
  /// carries. Never a similarity score: a line matches one of these exactly or it is not covered.</remarks>
  ORM_LEGACY_LINE_FORMS: array [0 .. 28] of TOrmLegacyLineForm = (
    (Name: 'property-not-stored'; Ids: '2'; Pattern: '^PROPERTY(?<c>{C}):[A-Z0-9_.]+READGET\k<c>WRITESET\k<c>;$'),
    (Name: 'getter-z'; Ids: '1A,2'; Pattern: '^FUNCTIONGETZ{C}:[A-Z0-9_.]+;$'),
    (Name: 'getter-z'; Ids: '2'; Pattern: '^PROPERTY(?<c>{C}):[A-Z0-9_.]+READGETZ\k<c>WRITESETZ?\k<c>;$'),
    (Name: 'getter-z'; Ids: '7'; Pattern: '^FUNCTIONTMC{T}\.GETZ{C}:[A-Z0-9_.]+;$'),
    (Name: 'client-key-guard'; Ids: 'CL-LOAD,CL-SAVE'; Pattern: '^IFOBJ\.(?<c>{C})<=0THENBEGINLOG\(MTERROR,''{T}\.(LOAD|SAVE):\k<c>MUSTBE>0''\);EXIT;$'),
    (Name: 'client-key-guard'; Ids: 'CL-LOAD,CL-SAVE,CL-DEL'; Pattern: '^LOG\(MTERROR,''{T}\.(LOAD|SAVE|DELETE):{C}MUSTBE>0''\);$'),
    (Name: 'client-nextid'; Ids: 'CL-NEXTID'; Pattern: '^IF\(TCOMMANDID\(RSPHDR\.COMMANDID\)=RSPDATA\)AND\(LENGTH\(RSPPAYLOAD\)=8\)THEN$'),
    (Name: 'doc-placeholder'; Ids: '1,1A,2,7'; Pattern: '^///(SUMMARYHERE|REMARKSHERE|</?SUMMARY>|</?REMARKS>)$'),
    (Name: 'with-assign'; Ids: '4'; Pattern: '^F(?<c>{C}):=\k<c>;$'),
    (Name: 'with-assign-to'; Ids: '6'; Pattern: '^(?<c>{C}):=F\k<c>;$'),
    (Name: 'value-assign'; Ids: '5'; Pattern: '^F(?<c>{C}):=VALUE\.\k<c>;$'),
    (Name: 'setter-assign'; Ids: '7'; Pattern: '^F{C}:=VALUE;$'),
    (Name: 'stream-write'; Ids: '10'; Pattern: '^RESULT:=RESULTANDASTREAM\.WRITEB\(F{C}\);$'),
    (Name: 'stream-read'; Ids: '11'; Pattern: '^RESULT:=RESULTANDASTREAM\.READ\(F{C}\);$'),
    (Name: 'name-accessor-z'; Ids: '1A,2'; Pattern: '^(FUNCTIONGETZNAME:STRING|PROCEDURESETZNAME\(CONSTVALUE:STRING\));$'),
    (Name: 'name-accessor-z'; Ids: '2'; Pattern: '^PROPERTYNAME:STRINGREADGETZNAMEWRITESETZNAME;$'),
    (Name: 'name-accessor-z'; Ids: '7'; Pattern: '^(FUNCTIONTMC{T}\.GETZNAME:STRING|PROCEDURETMC{T}\.SETZNAME\(CONSTVALUE:STRING\));$'),
    (Name: 'key-check-if'; Ids: '8,9'; Pattern: '^IFSTMP<>''''THENSTMP:=STMP\+'',(?<c>{C})''ELSESTMP:=''\k<c>'';$'),
    (Name: 'load-recordcount'; Ids: '8'; Pattern: '^RESULT:=QRYLOAD\.RECORDCOUNT>0;$'),
    (Name: 'client-key-guard'; Ids: 'CL-LOAD,CL-SAVE'; Pattern: '^IFOBJ\.(?<c>{C})<=0THENBEGINLOG\(MTERROR,''{T}\.(LOAD|SAVE):\k<c>MUSTBE>0''\);EXIT;END;$'),
    (Name: 'client-key-guard'; Ids: 'CL-DEL'; Pattern: '^IFA(?<c>{C})<=0THENBEGINLOG\(MTERROR,''{T}\.DELETE:\k<c>MUSTBE>0''\);EXIT;END;$'),
    (Name: 'client-key-guard'; Ids: 'CL-LOAD,CL-SAVE'; Pattern: '^IFTRIM\(OBJ\.(?<c>{C})\)=''''THENBEGINLOG\(MTERROR,''{T}\.(LOAD|SAVE):\k<c>[^'']*''\);EXIT;END;$'),
    (Name: 'client-key-guard'; Ids: 'CL-DEL'; Pattern: '^IFTRIM\(A(?<c>{C})\)=''''THENBEGINLOG\(MTERROR,''{T}\.DELETE:\k<c>[^'']*''\);EXIT;END;$'),
    (Name: 'client-nextid'; Ids: 'CL-NEXTID'; Pattern: '^IF\(TCOMMANDID\(RSPHDR\.COMMANDID\)=RSPDATA\)AND\(LENGTH\(RSPPAYLOAD\)=8\)THENMOVE\(RSPPAYLOAD\[0\],RESULT,SIZEOF\(RESULT\)\)$'),
    { 2.5 ORMBINDTS25: the pre-2.5 save of a one-byte enumeration (it raises FireDAC [Stan]-19 on BINARY(1)); Set1Byte now }
    (Name: 'enum-asbyte'; Ids: '9'; Pattern: '^F?QRYSAVE\.PARAMS\[\d+\]\.ASBYTE:=P?OBJ\.{C}\.TOBYTE;$'),
    (Name: 'enum-asbyte'; Ids: '8,8K'; Pattern: '^F?QRYLOAD\.PARAMBYNAME\(''(?<c>{C})''\)\.ASBYTE:=P?OBJ\.\k<c>\.TOBYTE;$'),
    { 2.5 ORMDATESAVE25: the pre-2.5 binding of a DATE / TIME column (FireDAC -338 on the prepared parameter); .Value now }
    (Name: 'date-asdatetime'; Ids: '9'; Pattern: '^F?QRYSAVE\.PARAMS\[\d+\]\.ASDATETIME:=P?OBJ\.{C};$'),
    (Name: 'date-asdatetime'; Ids: '8,8K'; Pattern: '^F?QRYLOAD\.PARAMBYNAME\(''(?<c>{C})''\)\.ASDATETIME:=P?OBJ\.\k<c>;$'),
    { 2.12: a new number up to 2.11, through NextID of the class (an access violation); NextSequence now }
    (Name: 'number-nextid'; Ids: '9,9K'; Pattern: '^(IFP?OBJ\.(?<c>{C})<=0THEN)?P?OBJ\.{C}:=NEXTID;$'));

/// <summary>True when an existing member equals a generated one under the legacy forms.</summary>
/// <param name="pExisting">The member in the unit (same preparation as for OrmLegacyCompareForm).</param>
/// <param name="pGenerated">The same member as the generator writes it.</param>
/// <param name="pNeeded">Receives the forms the match needs: those without which the two texts differ, in
/// declaration order; [] when the result is False.</param>
/// <returns>True when OrmLegacyCompareForm of both under ORM_LEGACY_ALL is equal.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmAdopt.AdoptRegionsText (DRagLint.FieldRepo.OrmAdopt.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmLegacyForm.OrmLegacyCompareForm, Include</para>
/// <para>Returns: OrmLegacyCompareForm(pExisting, ORM_LEGACY_ALL) = OrmLegacyCompareForm(pGenerated, ORM_LEGACY_ALL)</para>
/// <para>Mutates: pNeeded (out)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmLegacyForm.OrmLegacyCompareForm"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmLegacyMatch(const pExisting, pGenerated: string; out pNeeded: TOrmLegacyForms): Boolean;

/// <summary>The lines of a legacy region body that no generator form writes.</summary>
/// <param name="pId">The region id (8, CL-LOAD, ...); selects the TableTools line forms that apply.</param>
/// <param name="pOld">The body of an unhashed numbered ORM region as the unit holds it.</param>
/// <param name="pGenerated">The body (or bodies) the generator writes for that region.</param>
/// <param name="pTable">The table id (the table name with '$' as '_') the unit belongs to.</param>
/// <param name="pColumns">The column names of the table.</param>
/// <param name="pValueRetyped">True when a .Value line of pGenerated stands for a setter 2.5 replaced because it retyped the parameter;
/// False when the region writes .Value for every column (save form current).</param>
/// <returns>Each such line of pOld, trimmed, in order; empty when every line is generator output.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
/// <remarks>
/// 1.66 ORMT2-E (ORM redo T3 for update-orm). A line is generator output when either
/// (1) under ORM_LEGACY_ALL its token sequence occurs contiguously in the token stream of one pGenerated text -- so a
/// statement wrapped over other lines, an identifier in another case, a pX parameter, an 'end; // procedure' tail,
/// autodoc doc lines, the legacy data-service field names and the Inject spellings are no difference; or
/// (2) it is one of the TableTools line forms of region pId (ORM_LEGACY_LINE_FORMS: a fixed line pattern over the
/// columns and the table, compared without whitespace and case), e.g. 'fX:= X;' in region 4.
/// (3) 2.5, with pValueRetyped: it sets a query parameter with .AsInteger, .AsString or .AsFMTBCD and the generated line sets the
/// same parameter to the same value with .Value (ORM_RETYPED_LINE): the older binding of a SMALLINT / BLOB / NUMERIC / OCTETS column.
/// (4) 2.6, with or without pValueRetyped: SetBytes(parameter, column) where the generated line sets the same parameter to the
/// same column with .Value (a VARBINARY column), or .AsString of the field that the generated line reads with .AsAnsiString
/// into the same column (text in OCTETS).
/// A hand statement, argument, string or comment line is none of these. Blank lines and lines that hold only dropped tokens
/// are never returned. Pure.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmGen.TOrmGenerator.UpdateRegions.KeepsForeign (DRagLint.FieldRepo.OrmGen.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.OrmLegacyForm.FormTokens, DRagLint.FieldRepo.OrmLegacyForm.LineFormsOf, DRagLint.FieldRepo.OrmLegacyForm.LineKey, DRagLint.FieldRepo.OrmLegacyForm.OctetsReadKey, DRagLint.FieldRepo.OrmLegacyForm.OrmLegacyCompareForm, DRagLint.FieldRepo.OrmLegacyForm.ParamLineKey, DRagLint.FieldRepo.OrmLegacyForm.SetBytesAsValue, DRagLint.FieldRepo.OrmLegacyForm.TokenPiece, DRagLint.FieldRepo.OrmLegacyForm.WithoutAutoDoc, System.Generics.Collections.TDictionary.AddOrSetValue (+13 more)</para>
/// <para>Complexity: 16 (cyclomatic, outer body), 71 lines (full implementation)</para>
/// <seealso cref="DRagLint.FieldRepo.OrmLegacyForm.FormTokens"/>
/// <seealso cref="DRagLint.FieldRepo.OrmLegacyForm.LineFormsOf"/>
/// <seealso cref="DRagLint.FieldRepo.OrmLegacyForm.LineKey"/>
/// <seealso cref="DRagLint.FieldRepo.OrmLegacyForm.OctetsReadKey"/>
/// <seealso cref="DRagLint.FieldRepo.OrmLegacyForm.OrmLegacyCompareForm"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmLegacyForeignLines(const pId, pOld: string; const pGenerated: array of string; const pTable: string;
  const pColumns: TArray<string>; pValueRetyped: Boolean): TArray<string>;

/// <summary>The report names of a set of legacy forms.</summary>
/// <param name="pForms">The forms.</param>
/// <returns>ORM_LEGACY_FORM_NAMES of each, in declaration order; empty for [].</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.OrmAdopt.AdoptRegionsText (DRagLint.FieldRepo.OrmAdopt.pas)</para>
/// <para>Effect-free (proven)</para>
/// <!-- drag-lint:auto END -->
/// </remarks>
function OrmLegacyFormNames(pForms: TOrmLegacyForms): TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  System.Math,
  System.RegularExpressions,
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
    { 0-based line of the text the token starts on }
    Line: Integer;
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
  VPos, VSpan, VStart, VLine: Integer;
  VBreak: Boolean;
  VToken: TToken;

  procedure Add(pKind: TTokenKind; const pPiece: string);
  begin
    VToken := Default(TToken);
    VToken.Kind := pKind;
    VToken.Text := pPiece;
    VToken.Upper := if pKind = tkIdent then pPiece.ToUpper else pPiece;
    VToken.LineBreakBefore := VBreak;
    VToken.Line := VLine;
    VList.Add(VToken);
    VBreak := False;
  end;

begin
  VScan := ScanPascal(pText);
  VList := TList<TToken>.Create;
  try
    VPos := 1;
    VSpan := 0;
    VLine := 0;
    VBreak := False;
    while VPos <= Length(pText) do
    begin
      if (VSpan <= High(VScan.Spans)) and (VScan.Spans[VSpan].First = VPos) then
      begin
        VStart := VScan.Spans[VSpan].First;
        VPos := VScan.Spans[VSpan].Last;
        Inc(VSpan);
        Add(if CharInSet(pText[VStart], ['''', '#']) then tkString else tkComment, Copy(pText, VStart, VPos - VStart));
        { a multi-line comment moves the line on }
        Inc(VLine, Copy(pText, VStart, VPos - VStart).CountChar(#10));
        Continue;
      end;
      if pText[VPos] = #10 then
      begin
        VBreak := True;
        Inc(VLine);
      end;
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
{ The tokens of a text (pText already without its autodoc lines when pForms asks for that) with pForms applied. }
function FormTokens(const pText: string; pForms: TOrmLegacyForms): TArray<TToken>;
begin
  Result := Tokenize(pText);
  if olfEndTailComment in pForms then
    DropEndTails(Result);
  if olfInjectAttribute in pForms then
    UnifyInject(Result);
  if olfParamPrefix in pForms then
    UnprefixParams(Result);
  if olfDataServiceFields in pForms then
    UnifyFields(Result);
end;

{ The compare piece of one token: its text (upper case for an identifier under identifier-case) without whitespace and
  with one trailing space, so two identifiers in a row stay apart ('END' + 'ELSE' is not 'ENDELSE'). }
function TokenPiece(const pToken: TToken; pForms: TOrmLegacyForms): string;
var
  VBuilder: TStringBuilder;
begin
  VBuilder := TStringBuilder.Create;
  try
    for var VChar in (if (pToken.Kind = tkIdent) and (olfIdentifierCase in pForms) then pToken.Upper else pToken.Text) do
      if not VChar.IsWhiteSpace then
        VBuilder.Append(VChar);
    Result := VBuilder.Append(' ').ToString;
  finally
    VBuilder.Free;
  end;
end;

function OrmLegacyCompareForm(const pMember: string; pForms: TOrmLegacyForms): string;
var
  VBuilder: TStringBuilder;
begin
  VBuilder := TStringBuilder.Create;
  try
    for var VToken in FormTokens(if olfAutoDocLines in pForms then WithoutAutoDoc(pMember) else pMember, pForms) do
      if not VToken.Dropped then
        VBuilder.Append(TokenPiece(VToken, pForms));
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
end;

// The ORM_LEGACY_LINE_FORMS patterns of region pId with the column and table placeholders filled in.
function LineFormsOf(const pId, pTable: string; const pColumns: TArray<string>): TArray<TRegEx>;
var
  VCols: string;
begin
  Result := nil;
  VCols := '';
  for var VCol in pColumns do
    VCols := VCols + IfThen(VCols <> '', '|') + TRegEx.Escape(VCol.ToUpper);
  if VCols = '' then
    Exit;
  for var VForm in ORM_LEGACY_LINE_FORMS do
    if MatchText(pId, VForm.Ids.Split([','])) then
      Result := Result + [TRegEx.Create(VForm.Pattern.Replace('{C}', '(?:' + VCols + ')').Replace('{T}',
        TRegEx.Escape(pTable.ToUpper)))];
end;

{ A line upper case without whitespace: how ORM_LEGACY_LINE_FORMS compare it. }
function LineKey(const pLine: string): string;
var
  VBuilder: TStringBuilder;
begin
  VBuilder := TStringBuilder.Create(pLine.Length);
  try
    for var VChar in pLine do
      if not VChar.IsWhiteSpace then
        VBuilder.Append(VChar);
    Result := VBuilder.ToString.ToUpper;
  finally
    VBuilder.Free;
  end;
end;

{ The LineKey of a row read of text in OCTETS and of the .AsString line it had before 2.6, one text for both; '' for any other line. }
function OctetsReadKey(const pLine: string): string;
const
  PAT_READ = '^P?(OBJ\.\w+):=F?(QRYLOAD\.FIELDS\[\d+\])\.ASSTRING;$';
  PAT_READ_OCTETS = '^P?(OBJ\.\w+):=STRING\(F?(QRYLOAD\.FIELDS\[\d+\])\.ASANSISTRING\)(?:\.TRIMRIGHT\(\[#0\]\))?;$';
begin
  Result := '';
  for var VPattern: string in [PAT_READ, PAT_READ_OCTETS] do
  begin
    var VMatch: TMatch := TRegEx.Match(LineKey(pLine), VPattern);
    if VMatch.Success then
      Result := VMatch.Groups[1].Value + ':=' + VMatch.Groups[2].Value;
  end;
end;

{ SetBytes(parameter, value); as the .Value line of the same parameter and value; any other line as it is. }
function SetBytesAsValue(const pLine: string): string;
begin
  Result := TRegEx.Replace(LineKey(pLine), '^SETBYTES\((F?QRY(?:SAVE|LOAD)\.PARAM(?:S\[\d+\]|BYNAME\(''\w+''\))),(P?OBJ\.\w+)\);$', '$1.VALUE:=$2;');
end;

{ The LineKey of a parameter setter without its accessor, the F of the query field and the p of the parameter Obj. }
function ParamLineKey(const pLine: string): string;
begin
  Result := TRegEx.Replace(TRegEx.Replace(LineKey(pLine), 'VARFMTBCDCREATE\((P?OBJ\.\w+)\)', '$1'), '^F?(QRY(?:SAVE|LOAD)\.PARAM(?:S\[\d+\]|BYNAME\(''\w+''\)))\.\w+:=P?(OBJ\.)', '$1:=$2');
end;

function OrmLegacyForeignLines(const pId, pOld: string; const pGenerated: array of string; const pTable: string;
  const pColumns: TArray<string>; pValueRetyped: Boolean): TArray<string>;
const
  { LineKey patterns: a parameter set with .Value, and one set with an accessor .Value replaced in 2.5 }
  ORM_VALUE_LINE = '^F?QRY(SAVE|LOAD)\.PARAM[^:]*\.VALUE:=';
  ORM_RETYPED_LINE = '^F?QRY(SAVE|LOAD)\.PARAM[^:]*\.AS(INTEGER|STRING|FMTBCD):=';
  READ_OCTETS = '.AsAnsiString)';
var
  VForms: TArray<TRegEx>;
  VLineText: string;
  VText, VPiece: string;
  VSource: TArray<string>;
  VWritten: TArray<string>;
  VLines: TDictionary<Integer, string>;
  VOrder: TList<Integer>;
  VValueLines: TArray<string>;
  VOctetsReads: TArray<string>;
  VValueForm, VRetypedForm: TRegEx;
begin
  Result := nil;
  VWritten := nil;
  VValueLines := nil;
  VOctetsReads := nil;
  VValueForm := TRegEx.Create(ORM_VALUE_LINE);
  VRetypedForm := TRegEx.Create(ORM_RETYPED_LINE);
  VForms := LineFormsOf(pId, pTable, pColumns);
  for VText in pGenerated do
  begin
    VWritten := VWritten + [' ' + OrmLegacyCompareForm(VText, ORM_LEGACY_ALL)];
    for var VGenLine in VText.Split([#10]) do
      if VValueForm.IsMatch(LineKey(VGenLine)) then
        VValueLines := VValueLines + [ParamLineKey(VGenLine)]
      else if ContainsText(VGenLine, READ_OCTETS) then
        VOctetsReads := VOctetsReads + [OctetsReadKey(VGenLine)];
  end;
  VText := WithoutAutoDoc(pOld);
  VSource := VText.Split([#10]);
  VLines := TDictionary<Integer, string>.Create;
  VOrder := TList<Integer>.Create;
  try
    { the compare form of each source line: the pieces of the live tokens that start on it }
    for var VToken in FormTokens(VText, ORM_LEGACY_ALL) do
    begin
      if VToken.Dropped then
        Continue;
      if not VLines.TryGetValue(VToken.Line, VPiece) then
      begin
        VPiece := '';
        VOrder.Add(VToken.Line);
      end;
      VLines.AddOrSetValue(VToken.Line, VPiece + TokenPiece(VToken, ORM_LEGACY_ALL));
    end;
    for var VLine in VOrder do
    begin
      VPiece := ' ' + VLines[VLine];
      VLineText := if VLine <= High(VSource) then VSource[VLine].Trim else VPiece.Trim;
      var VFound: Boolean := False;
      for var VGen in VWritten do
        VFound := VFound or VGen.Contains(VPiece);
      for var VForm in VForms do
        VFound := VFound or VForm.IsMatch(LineKey(VLineText));
      VFound := VFound or (pValueRetyped and VRetypedForm.IsMatch(LineKey(VLineText)) and MatchStr(ParamLineKey(VLineText), VValueLines));
      VFound := VFound or ((SetBytesAsValue(VLineText) <> LineKey(VLineText)) and MatchStr(ParamLineKey(SetBytesAsValue(VLineText)), VValueLines));
      VFound := VFound or ((OctetsReadKey(VLineText) <> '') and MatchStr(OctetsReadKey(VLineText), VOctetsReads));
      if not VFound then
        Result := Result + [VLineText];
    end;
  finally
    VOrder.Free;
    VLines.Free;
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
