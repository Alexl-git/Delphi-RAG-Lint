unit DRagLint.Index.NonUnit;

/// <summary>2.5 LIBNONUNIT25: tells a source file that is not a Delphi compilation unit (a script sample, a
/// generator template, an include fragment) from a broken unit, by the shape of its text.</summary>
/// <remarks>The folder / library walk asks this only for a file whose parse had ERROR / MISSING tree nodes, so a
/// file that parses is never classified. A non-unit keeps its files row (incremental runs skip it) but no
/// symbols, references or facts, and is counted in skipped-non-unit= instead of parse-errors=. The rules, in
/// order (the first that applies wins):
/// <para>1. an .inc file whose first token can only stand inside a section its host opens: a declaration item with
/// no section keyword (<c>X = 10;</c>, <c>A: array[..] of string = (</c>), a string literal, markup (<c>&lt;</c>) or a
/// statement word (if / while / for / ...). An include that starts with a section or routine keyword (type, procedure,
/// begin, ...) or with a uses-list shape (<c>SysUtils;</c>, <c>A, B</c>) is NOT classified: its parse error stays
/// real (the 152c uses-fragment rule and M4 "an include used as code keeps its DIAG" still decide it);</para>
/// <para>2. a template placeholder (<c>%NAME%</c>) as the name of the unit / program / library / package header;</para>
/// <para>3. a <c>unit X;</c> header not followed by <c>interface</c> (an interpreter script sample, a macro template
/// such as JvExVCL's <c>WARNINGHEADER</c>): never valid Delphi;</para>
/// <para>4. a .pas file whose first word is not a unit / program / library / package header (a bare
/// <c>var .. begin .. end;</c> script).</para>
/// An include directive ({$I} / {$INCLUDE}) declines rule 4 when it stands before the first word, and rule 3 when
/// it stands right before a section keyword (uses, type, implementation, ...): the include may supply the header or
/// the interface keyword. Include directives are otherwise skipped (JvExVCL's {$I jvcl.inc} before WARNINGHEADER). Comments, other directives and string literals are skipped. Pure; thread-safe.</remarks>

interface

type
  /// <summary>Why a file is not a compilation unit; nukNone = it is (or may be) one.</summary>
  TNonUnitKind = (nukNone, nukIncFragment, nukTemplate, nukUnitWithoutInterface, nukHeadless);

/// <summary>Classifies a file that failed to parse by the shape of its text.</summary>
/// <param name="pPath">The file path; only its extension is read (no path rule).</param>
/// <param name="pSource">The file text.</param>
/// <returns>The non-unit kind, or nukNone when the file looks like a (broken) compilation unit.</returns>
/// <remarks>Call it only for a file whose parse had tree errors: a clean .inc would be nukIncFragment too.</remarks>
function ClassifyNonUnit(const pPath, pSource: string): TNonUnitKind;

/// <summary>The short reason printed on the walk's NONUNIT line.</summary>
/// <param name="pKind">The kind.</param>
/// <returns>inc-fragment, template, unit-without-interface, headless, or '' for nukNone.</returns>
function NonUnitKindText(pKind: TNonUnitKind): string;

/// <summary>2.10 R6: does this text open as C or C++ and so cannot be Delphi?</summary>
/// <param name="pText">The start of a file.</param>
/// <returns>True when the first thing after blanks and // lines is <c>/*</c>, a preprocessor line (#include, #ifdef ...),
/// <c>namespace X {</c>, <c>template &lt;</c> or <c>extern "</c>; none of them can stand in Delphi source.</returns>
function IsCSource(const pText: string): Boolean;

/// <summary>2.10 R6: is this file an include of C or C++?</summary>
/// <param name="pPath">The file; only an .inc is opened, and only its start is read.</param>
/// <returns>IsCSource of its start; False for another extension and for a file that cannot be read.</returns>
/// <remarks>A Python or C++ package inside a project folder brings hundreds of generated .inc files. A walk leaves them out.</remarks>
function IsCSourceInclude(const pPath: string): Boolean;

implementation

uses
  System.Classes,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils;

type
  { One significant token: a word, a single symbol, or (Incl) an include directive. }
  TNuTok = record
    Text: string;
    Incl: Boolean;
  end;

  { Reads significant tokens, skipping blanks, comments, other directives and strings. }
  TNuScanner = record
    Src: string;
    Pos: Integer;
    function Next(out pTok: TNuTok): Boolean;
  end;

function IsIncludeDirective(const pBody: string): Boolean;
begin
  var B: string:= UpperCase(pBody);
  Result:= B.StartsWith('$I ') or B.StartsWith('$I'#9) or B.StartsWith('$INCLUDE');
end;

function TNuScanner.Next(out pTok: TNuTok): Boolean;
begin
  pTok.Text:= '';
  pTok.Incl:= False;
  var Len: Integer:= Length(Src);
  while Pos <= Len do
  begin
    var C: Char:= Src[Pos];
    if (C <= ' ') or (C = #$FEFF) then { a byte-order mark the caller left in counts as a blank }
      Inc(Pos)
    else if C = '{' then
    begin
      var Close: Integer:= System.Pos('}', Src, Pos + 1);
      if Close = 0 then Close:= Len + 1;
      if IsIncludeDirective(Copy(Src, Pos + 1, Close - Pos - 1)) then
      begin
        pTok.Incl:= True;
        Pos:= Close + 1;
        Exit(True);
      end;
      Pos:= Close + 1;
    end
    else if (C = '(') and (Pos < Len) and (Src[Pos + 1] = '*') then
    begin
      var Close: Integer:= System.Pos('*)', Src, Pos + 2);
      if Close = 0 then Close:= Len;
      if IsIncludeDirective(Copy(Src, Pos + 2, Close - Pos - 2)) then
      begin
        pTok.Incl:= True;
        Pos:= Close + 2;
        Exit(True);
      end;
      Pos:= Close + 2;
    end
    else if (C = '/') and (Pos < Len) and (Src[Pos + 1] = '/') then
    begin
      while (Pos <= Len) and (Src[Pos] <> #10) do Inc(Pos);
    end
    else if C = '''' then
    begin
      Inc(Pos);
      while (Pos <= Len) and (Src[Pos] <> '''') and (Src[Pos] <> #10) do Inc(Pos);
      Inc(Pos);
      pTok.Text:= '''';
      Exit(True);
    end
    else if CharInSet(C, ['A'..'Z', 'a'..'z', '_', '0'..'9', '%', '.']) then
    begin
      var Start: Integer:= Pos;
      while (Pos <= Len) and CharInSet(Src[Pos], ['A'..'Z', 'a'..'z', '_', '0'..'9', '%', '.']) do Inc(Pos);
      pTok.Text:= Copy(Src, Start, Pos - Start);
      Exit(True);
    end
    else
    begin
      pTok.Text:= C;
      Inc(Pos);
      Exit(True);
    end;
  end;
  Result:= False;
end;

{ Whether pWord may follow an include that supplies a unit's `interface` (a section or routine keyword). }
function IsSectionWord(const pWord: string): Boolean;
const
  WORDS: array[0..23] of string = ('uses', 'type', 'const', 'var', 'resourcestring', 'threadvar', 'procedure',
    'function', 'implementation', 'initialization', 'finalization', 'begin', 'end', 'exports', 'interface', 'unit',
    'program', 'library', 'package', 'constructor', 'destructor', 'class', 'label', 'asm');
begin
  Result:= False;
  for var W: string in WORDS do
    if SameText(pWord, W) then Exit(True);
end;

{ The next token that is not an include directive; pSawIncl is set when one was skipped. }
function NextNonIncl(var pSc: TNuScanner; out pTok: TNuTok; var pSawIncl: Boolean): Boolean;
begin
  Result:= pSc.Next(pTok);
  while Result and pTok.Incl do
  begin
    pSawIncl:= True;
    Result:= pSc.Next(pTok);
  end;
end;

{ Whether pWord opens a statement (a statement-list fragment starts with it). }
function IsStatementWord(const pWord: string): Boolean;
const
  WORDS: array[0..8] of string = ('if', 'while', 'for', 'repeat', 'case', 'with', 'try', 'raise', 'inherited');
begin
  Result:= False;
  for var W: string in WORDS do
    if SameText(pWord, W) then Exit(True);
end;

{ Whether pTok is the one-character symbol pCh. }
function IsSym(const pTok: TNuTok; pCh: Char): Boolean;
begin
  Result:= (Length(pTok.Text) = 1) and (pTok.Text[1] = pCh);
end;

{ Rule 1: an include whose first token can only stand INSIDE a section the host opens. }
function IsIncFragment(var pSc: TNuScanner): Boolean;
begin
  var Tok: TNuTok;
  var SawIncl: Boolean:= False;
  Result:= False;
  if NextNonIncl(pSc, Tok, SawIncl) then
  begin
    if IsSym(Tok, '''') or IsSym(Tok, '<') or IsStatementWord(Tok.Text) then
      Result:= True
    else if (not Tok.Text.IsEmpty) and CharInSet(Tok.Text[1], ['A'..'Z', 'a'..'z', '_']) and not IsSectionWord(Tok.Text)
            and NextNonIncl(pSc, Tok, SawIncl) then
      Result:= IsSym(Tok, '=') or IsSym(Tok, ':');
  end;
end;

{ Rules 3 and 4 after the first word pHead: the header name up to its ';', then the word after it. }
function ClassifyAfterHead(var pSc: TNuScanner; const pHead, pExt: string; pSawIncl: Boolean): TNonUnitKind;  // dl:ok boolean-flag-parameter@7fd9 -- REVIEWED 2026-12-23 v250 LIBNONUNIT25: pSawIncl is scanner state (an include was skipped before pHead), not a behaviour switch
begin
  Result:= nukNone;
  if not MatchText(pHead, ['unit', 'program', 'library', 'package']) then
  begin
    if SameText(pExt, '.pas') and not pSawIncl then Result:= nukHeadless;
    Exit;
  end;
  var Tok: TNuTok;
  var SawIncl: Boolean:= pSawIncl;
  var SawSemi: Boolean:= False;
  while (not SawSemi) and NextNonIncl(pSc, Tok, SawIncl) do
  begin
    if Tok.Text.Contains('%') then Exit(nukTemplate);
    SawSemi:= IsSym(Tok, ';');
  end;
  if SameText(pHead, 'unit') and SawSemi then
  begin
    SawIncl:= False;
    if not NextNonIncl(pSc, Tok, SawIncl) then
      Result:= if SawIncl then nukNone else nukUnitWithoutInterface
    else if not (SameText(Tok.Text, 'interface') or (SawIncl and IsSectionWord(Tok.Text))) then
      Result:= nukUnitWithoutInterface;
  end;
end;

function ClassifyNonUnit(const pPath, pSource: string): TNonUnitKind;
begin
  var Ext: string:= LowerCase(ExtractFileExt(pPath));
  Result:= nukNone;
  var Sc: TNuScanner;
  Sc.Src:= pSource;
  Sc.Pos:= 1;
  var Tok: TNuTok;
  var SawIncl: Boolean:= False;
  if SameText(Ext, '.inc') then
  begin
    if IsIncFragment(Sc) then Result:= nukIncFragment;
  end
  else if NextNonIncl(Sc, Tok, SawIncl) then
    Result:= ClassifyAfterHead(Sc, Tok.Text, Ext, SawIncl);
end;

function NonUnitKindText(pKind: TNonUnitKind): string;
const
  TEXTS: array[TNonUnitKind] of string = ('', 'inc-fragment', 'template', 'unit-without-interface', 'headless');
begin
  Result:= TEXTS[pKind];
end;

function IsCSource(const pText: string): Boolean;
const
  { up to three characters of a byte-order mark first }
  OPENS_AS_C = '\A[^\x00-\x7F]{0,3}\s*+(?://[^\n]*+\n\s*+)*+(?:/\*|#\s*(?:include|if|ifdef|ifndef|define|undef|pragma|error)\b|' +
    '(?:inline\s+)?namespace\s+[\w:]*\s*\{|template\s*<|extern\s*")';
begin
  Result:= TRegEx.IsMatch(pText, OPENS_AS_C);
end;

function IsCSourceInclude(const pPath: string): Boolean;
const
  HEAD_BYTES = 8192; { a licence text in // lines fits }
begin
  Result:= False;
  if not SameText(ExtractFileExt(pPath), '.inc') then Exit;
  var Head: TBytes;
  try
    var Source: TFileStream:= TFileStream.Create(pPath, fmOpenRead or fmShareDenyNone);
    try
      SetLength(Head, HEAD_BYTES);
      SetLength(Head, Source.Read(Head, 0, HEAD_BYTES));
    finally
      Source.Free;
    end;
  except  // dl:ok try-except-swallowed@0df8 -- the walk opens the file again and says what is wrong
    on EStreamError do Exit;
  end;
  Result:= IsCSource(TEncoding.ANSI.GetString(Head));
end;

end.
