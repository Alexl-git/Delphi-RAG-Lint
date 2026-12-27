unit DRagLint.Doc.Cref;

{ The names a doc comment refers to: <see cref="..">, <seealso cref=".."> and <exception cref="..">. One reader of the
  notations for the lint rule doc-cref-unresolved and the pages of `site`: a qualified or short name, the Unit|Name form of
  Documentation Insight, a .NET prefix (T:, M:), type parameters, a parameter list or an overload number behind the name.
  Pure text; no index. }

interface

type
  /// <summary>What the text of a cref is.</summary>
  /// <remarks>crName = a dotted identifier path; crTopic = Z: or !:, a page or a name another tool resolves;
  /// crText = anything else, the empty text included.</remarks>
  TCrefKind = (crName, crTopic, crText);

  /// <summary>One cref in the text of a doc comment.</summary>
  TCrefSpan = record
    /// <summary>The element: see, seealso, exception or permission (lower case).</summary>
    Tag: string;
    /// <summary>The text between the quotes, as written.</summary>
    Cref: string;
    /// <summary>The line of the comment block it stands on, from 0.</summary>
    LineIndex: Integer;
  end;

/// <summary>Reads the text of a cref.</summary>
/// <param name="ACref">The text between the quotes; entities may be encoded.</param>
/// <param name="AUnit">The unit in front of `|`; '' when there is none.</param>
/// <param name="AName">The dotted name without prefix, type parameters, parameter list and overload number; '' unless
/// the result is crName.</param>
/// <returns>The kind.</returns>
function ParseCref(const ACref: string; out AUnit, AName: string): TCrefKind;

/// <summary>The crefs a person wrote in a doc comment block.</summary>
/// <param name="ARawBlock">The block as the index stores it (symbol_docs.raw_block).</param>
/// <returns>The spans in text order. What `document` writes is left out: the block between its BEGIN and END marks and an
/// exception element that starts with its mark; doc-engine-refresh owns those.</returns>
function HandWrittenCrefs(const ARawBlock: string): TArray<TCrefSpan>;

implementation

uses
  System.SysUtils
  , System.RegularExpressions
  ,
  DRagLint.Core.Encoding; // dl:unit DRagLint.Core.Encoding accepted -- the two constants are the one pattern of a name in the source

const
  RE_CREF = '<(see|seealso|exception|permission)\s+cref\s*=\s*(?:"([^"]*)"|''([^'']*)'')[^>]*>(\s*<!-- drag-lint:auto)?';
  G_TAG = 1;
  G_DOUBLE = 2;
  G_SINGLE = 3;
  G_MARK = 4;
  RE_PATH = '^&?[' + RE_NAME_START + '][' + RE_NAME_CHAR + ']*(\.&?[' + RE_NAME_START + '][' + RE_NAME_CHAR + ']*)*$';
  RE_GENERIC = '<[^<>]*>|\{[^{}]*\}|``?\d+';
  FENCE_BEGIN = 'drag-lint:auto BEGIN';
  FENCE_END = 'drag-lint:auto END';
  UNIT_MARK = '|';

function DecodeEntities(const AText: string): string;
begin
  Result:= AText.Replace('&lt;', '<').Replace('&gt;', '>').Replace('&quot;', '"').Replace('&apos;', '''').Replace('&amp;', '&');
end;

{ TList<TPair<K, V>> has brackets inside brackets: from the inside out }
function WithoutGenerics(const AText: string): string;
var
  LBefore: string;
begin
  var LGeneric: TRegEx:= TRegEx.Create(RE_GENERIC);
  Result:= AText;
  repeat
    LBefore:= Result;
    Result:= LGeneric.Replace(Result, '');
  until SameStr(Result, LBefore);
end;

function ParseCref(const ACref: string; out AUnit, AName: string): TCrefKind;
begin
  AUnit:= '';
  AName:= '';
  var LText: string:= DecodeEntities(ACref).Trim;
  if (Length(LText) > 1) and (LText[2] = ':') then
  begin
    if CharInSet(LText[1], ['Z', 'z', '!']) then Exit(crTopic);
    if not CharInSet(LText[1], ['T', 'M', 'P', 'F', 'E', 'N']) then Exit(crText);
    LText:= LText.Substring(2);
  end;
  var LCut: Integer:= LText.IndexOf('(');
  if LCut >= 0 then LText:= LText.Substring(0, LCut);
  LCut:= LText.IndexOf('/');
  if LCut >= 0 then LText:= LText.Substring(0, LCut);
  LText:= WithoutGenerics(LText).Trim;
  LCut:= LText.IndexOf(UNIT_MARK);
  if LCut >= 0 then
  begin
    AUnit:= LText.Substring(0, LCut).Trim;
    LText:= LText.Substring(LCut + 1).Trim;
  end;
  if TRegEx.IsMatch(LText, RE_PATH) and ((AUnit = '') or TRegEx.IsMatch(AUnit, RE_PATH)) then
  begin
    AName:= LText.Replace('&', '');
    Exit(crName);
  end;
  AUnit:= '';
  Result:= crText;
end;

function HandWrittenCrefs(const ARawBlock: string): TArray<TCrefSpan>;
begin
  Result:= nil;
  if not ARawBlock.Contains('cref') then Exit;
  var LCref: TRegEx:= TRegEx.Create(RE_CREF, [roIgnoreCase]);
  var LFenced: Boolean:= False;
  var LLines: TArray<string>:= ARawBlock.Split([#10]);
  for var I: Integer:= 0 to High(LLines) do
  begin
    if LLines[I].Contains(FENCE_BEGIN) then LFenced:= True
    else if LLines[I].Contains(FENCE_END) then LFenced:= False;
    if LFenced then Continue;
    for var LMatch: TMatch in LCref.Matches(LLines[I]) do
    begin
      if LMatch.Groups.Count > G_MARK then Continue;
      var LSpan: TCrefSpan;
      LSpan.Tag:= LMatch.Groups[G_TAG].Value.ToLower;
      LSpan.Cref:= LMatch.Groups[if LMatch.Groups.Count > G_SINGLE then G_SINGLE else G_DOUBLE].Value;
      LSpan.LineIndex:= I;
      Result:= Result + [LSpan];
    end;
  end;
end;

end.
