unit DRagLint.Site.GuideText;

{ drag-lint 2.9 -- Markdown of a guide as HTML. The text of a guide is data: every character of it goes through HtmlEscape, HTML in
  it is shown as text, an image is shown as its description, and an address becomes a link only when the caller says so.

  Read: headings (# and underlined), paragraphs, line breaks, bold, italic, struck out, code, fenced and indented code blocks, lists
  in lists, quotes, tables, rules, [text](address), <https://address>, [[name]], [[name|text]]. A front matter block and an HTML
  comment that starts a line (up to the end of the line where it ends) are dropped. Everything else stays text. Pure text, no files. }

interface

uses
  System.Generics.Collections;

const
  /// <summary>What the id of a heading starts with, so that no heading takes the id of another part of the page.</summary>
  GUIDE_ANCHOR_PREFIX = 'g-';

type
  /// <summary>What a link of a guide becomes.</summary>
  TGuideLink = record
    /// <summary>The address, not escaped; '' shows the text without a link.</summary>
    Href: string;
    /// <summary>The text of a [[name]] without its own text.</summary>
    Caption: string;
    /// <summary>True shows Caption as code.</summary>
    IsCode: Boolean;
    /// <summary>True for an address outside the site.</summary>
    IsOutside: Boolean;
  end;

  /// <summary>Answers where a link leads.</summary>
  /// <param name="pTarget">The name or address as written.</param>
  /// <param name="pLine">The line of the file, from 1.</param>
  /// <returns>The link; never an address taken over from the text without a check.</returns>
  TGuideLinkResolver = reference to function(const pTarget: string; pLine: Integer): TGuideLink;

  /// <summary>Gives the HTML of a code block that names a source region.</summary>
  /// <param name="pRegion">What follows <c>region:</c>.</param>
  /// <param name="pLine">The line of the file, from 1.</param>
  /// <returns>Escaped HTML; '' keeps the text of the block.</returns>
  TGuideRegion = reference to function(const pRegion: string; pLine: Integer): string;

  /// <summary>The answers a guide needs from outside; nil = no links, no regions.</summary>
  TGuideHooks = record
    /// <summary>For [[name]].</summary>
    NameLink: TGuideLinkResolver;
    /// <summary>For [text](address) and an address in angle brackets.</summary>
    AddressLink: TGuideLinkResolver;
    /// <summary>For a code block marked region:Unit.Name.</summary>
    Region: TGuideRegion;
  end;

  /// <summary>One guide as HTML.</summary>
  TGuideHtml = record
    /// <summary>The body; 7-bit, every text of the guide escaped.</summary>
    Html: string;
    /// <summary>The words a reader sees, for the search; without the text of regions.</summary>
    Plain: string;
    /// <summary>The ids of the headings, in text order.</summary>
    Anchors: TArray<string>;
    /// <summary>The id of the heading that was left out as the title of the page; '' when none was.</summary>
    TitleAnchor: string;
  end;

/// <summary>Turns Markdown into HTML.</summary>
/// <param name="pText">The text of the file, any line ends.</param>
/// <param name="pHooks">Where links lead.</param>
/// <param name="pDropTitle">True leaves out a # heading that is the first block: the page shows it as its title.</param>
/// <returns>The parts of the page; the same text and answers give the same bytes.</returns>
function RenderGuide(const pText: string; const pHooks: TGuideHooks; pDropTitle: Boolean): TGuideHtml;

/// <summary>The id a heading gets, as GitHub builds it, with GUIDE_ANCHOR_PREFIX in front.</summary>
/// <param name="pHeading">The words of the heading, or the part of an address after #.</param>
/// <returns>Lower case, blanks as '-', without other signs.</returns>
function GuideAnchor(const pHeading: string): string;

implementation

uses
  System.SysUtils,
  System.Character, System.Math, System.RegularExpressions, DRagLint.Site.Html;

const
  LF = #10;
  { deeper nesting stays text; a guide never needs it and a hostile one cannot exhaust the stack }
  MAX_BLOCK_DEPTH = 12;
  MAX_INLINE_DEPTH = 8;
  MAX_LABEL = 1000;
  MAX_NAME = 300;
  CODE_INDENT = 4;
  MIN_FENCE = 3;
  MIN_RULE = 3;
  MAX_HEADING = 6;
  { h1 is the title in the header of the page }
  TOP_HEADING = 2;
  REGION_MARK = 'region:';
  COMMENT_OPEN = '<!--';
  COMMENT_CLOSE = '-->';
  RE_ITEM = '^( {0,3})([-*+]|(\d{1,9})[.)])( +|$)';
  RE_OUTSIDE_IN_BRACKETS = '^<((?:https?://|mailto:)[^\s<>]+)>';
  ENTITIES: array[0..5] of string = ('&lt;', '&gt;', '&amp;', '&quot;', '&apos;', '&nbsp;');
  ENTITY_TEXTS: array[0..5] of string = ('<', '>', '&', '"', '''', ' ');
  HARD_BREAK = '  ';
  NAME_OPEN = '[[';
  NAME_CLOSE = ']]';
  G_INDENT = 1;
  G_MARKER = 2;
  G_NUMBER = 3;
  G_GAP = 4;

type
  TGuideLine = record
    Text: string;
    No: Integer;
  end;

  TGuideLines = TArray<TGuideLine>;

  { the pairs that change the look of a text }
  TPairSign = (psBoldStar, psBoldLine, psStruck, psStar, psLine);

  { the scan of one run of text: where it is, where the text not yet written starts, where the code spans are, which closing signs
    are not there }
  TInlineScan = record
    Text: string;
    At: Integer;
    Unwritten: Integer;
    { the line of the file at At }
    Line: Integer;
    Depth: Integer;
    { False inside the text of a link }
    Links: Boolean;
    { for the start of each code span its end; 0 elsewhere }
    CodeEnd: TArray<Integer>;
    Missing: array[TPairSign] of Boolean;
    function Has(const pSign: string): Boolean;
    procedure FindCode;
    procedure PassRun;
    function IsBlank(pAt: Integer): Boolean;
    function IsLetter(pAt: Integer): Boolean;
    function Closer(pSign: TPairSign): Integer;
    function TryLink(out pLabel, pTarget: string; out pEnd: Integer): Boolean;
  end;

  TGuideReader = class  // dl:ok high-response@f914 -- REVIEWED 2026-12-25: one small method per element of Markdown; the count is the number of elements
  strict private
    FHooks: TGuideHooks;
    FOut: TStringBuilder;
    FPlain: TStringBuilder;
    FAnchors: TList<string>;
    FUsed: TDictionary<string, Integer>;
    FDropTitle: Boolean;
    FOutside: TRegEx;
    FItem: TRegEx;
    FTitleAnchor: string;
    procedure Say(const pText: string);
    procedure Blocks(const pLines: TGuideLines; pDepth: Integer; pTight: Boolean);
    procedure Paragraph(const pText: string; pLine: Integer; pTight: Boolean);
    procedure Heading(const pText: string; pLevel, pLine: Integer);
    procedure CodeBlock(const pLines: TArray<string>);
    function Fence(const pLines: TGuideLines; pAt: Integer): Integer;
    function IndentedCode(const pLines: TGuideLines; pAt: Integer): Integer;
    function Quote(const pLines: TGuideLines; pAt, pDepth: Integer): Integer;
    function List(const pLines: TGuideLines; pAt, pDepth: Integer): Integer;
    function Table(const pLines: TGuideLines; pAt: Integer): Integer;
    procedure Row(const pLine: TGuideLine; const pTag: string; pCells: Integer);
    procedure Inlines(const pText: string; pLine, pDepth: Integer; pLinks: Boolean);
    procedure Flush(var pScan: TInlineScan; pNext: Integer);
    function CodeSpan(var pScan: TInlineScan): Boolean;
    function LineEnd(var pScan: TInlineScan): Boolean;
    function Escaped(var pScan: TInlineScan): Boolean;
    function Entity(var pScan: TInlineScan): Boolean;
    function OutsideLink(var pScan: TInlineScan): Boolean;
    function Image(var pScan: TInlineScan): Boolean;
    function NameLink(var pScan: TInlineScan): Boolean;
    function AddressLink(var pScan: TInlineScan): Boolean;
    function Pair(var pScan: TInlineScan): Boolean;
    procedure Link(const pLink: TGuideLink; const pLabel: string; pLine, pDepth: Integer; pIsName: Boolean);
  public
    constructor Create(const pHooks: TGuideHooks; pDropTitle: Boolean);
    destructor Destroy; override;
    function Render(const pText: string): TGuideHtml;
  end;

const
  PAIR_SIGNS: array[TPairSign] of string = ('**', '__', '~~', '*', '_');
  PAIR_TAGS: array[TPairSign] of string = ('strong', 'strong', 'del', 'em', 'em');

function GuideAnchor(const pHeading: string): string;
begin
  var SB:= TStringBuilder.Create(GUIDE_ANCHOR_PREFIX);
  try
    for var C in pHeading.Trim.ToLowerInvariant do
      if (C = ' ') or (C = '-') then
        SB.Append('-')
      else if (C = '_') or C.IsLetterOrDigit then
        SB.Append(C);
    Result:= SB.ToString;
  finally
    SB.Free;
  end;
end;

function IndentOf(const pText: string): Integer;
begin
  Result:= 0;
  while (Result < Length(pText)) and (pText.Chars[Result] = ' ') do
    Inc(Result);
end;

{ a line of the same three or more signs, blanks between them allowed }
function IsRule(const pText: string): Boolean;
begin
  var S:= pText.Replace(' ', '');
  if (Length(S) < MIN_RULE) or not CharInSet(S[1], ['-', '*', '_']) then
    Exit(False);
  Result:= S = StringOfChar(S[1], Length(S));
end;

{ 1 for a line of =, 2 for a line of -, else 0 }
function UnderlineLevel(const pText: string): Integer;
begin
  var S:= pText.Trim;
  if (S = '') or (IndentOf(pText) >= CODE_INDENT) then
    Exit(0);
  Result:= if S = StringOfChar('=', Length(S)) then 1 else if S = StringOfChar('-', Length(S)) then 2 else 0;
end;

{ the level of a # heading and its words; 0 = none }
function HeadingLevel(const pText: string; out pWords: string): Integer;
begin
  pWords:= '';
  var S:= pText.Trim;
  Result:= 0;
  while (Result < Length(S)) and (S.Chars[Result] = '#') do
    Inc(Result);
  if (Result > MAX_HEADING) or (IndentOf(pText) >= CODE_INDENT) or ((Result < Length(S)) and (S.Chars[Result] <> ' ')) then
    Exit(0);
  pWords:= S.Substring(Result).Trim;
  var Bare:= pWords.TrimRight(['#']);
  if (Bare = '') or Bare.EndsWith(' ') then
    pWords:= Bare.Trim;
end;

{ the sign and the length of the fence a line opens or closes; 0 = none }
function FenceLength(const pText: string; out pSign: Char; out pInfo: string): Integer;
begin
  Result:= 0;
  pSign:= #0;
  pInfo:= '';
  var S:= pText.TrimLeft;
  if (S = '') or (IndentOf(pText) >= CODE_INDENT) or not CharInSet(S[1], ['`', '~']) then
    Exit;
  pSign:= S[1];
  while (Result < Length(S)) and (S.Chars[Result] = pSign) do
    Inc(Result);
  pInfo:= S.Substring(Result).Trim;
  if (Result < MIN_FENCE) or ((pSign = '`') and pInfo.Contains('`')) then
    Result:= 0;
end;

{ the cells of a table row; \| is a sign inside a cell }
function CellsOf(const pText: string): TArray<string>;
const
  KEPT = #1;
begin
  var S:= pText.Trim.Replace('\|', KEPT);
  if S.StartsWith('|') then
    S:= S.Substring(1);
  if S.EndsWith('|') then
    S:= S.Substring(0, Length(S) - 1);
  Result:= S.Split(['|']);
  for var I:= 0 to High(Result) do
    Result[I]:= Result[I].Trim.Replace(KEPT, '|');
end;

{ the line under the head of a table: only -, : and | }
function IsTableLine(const pText: string): Boolean;
begin
  Result:= pText.Contains('|');
  if Result then
    for var Cell in CellsOf(pText) do
    begin
      var Dashes:= Cell.Trim([':']);
      if (Dashes = '') or (Dashes <> StringOfChar('-', Length(Dashes))) then
        Exit(False);
    end;
end;

{ ---------- the scan of a run of text ---------- }

function TInlineScan.Has(const pSign: string): Boolean;
begin
  Result:= string.CompareOrdinal(Text, At, pSign, 0, Length(pSign)) = 0;
end;

{ a run of equal signs that opens nothing is text, all of it }
procedure TInlineScan.PassRun;
begin
  var Sign:= Text.Chars[At];
  while (At < Length(Text)) and (Text.Chars[At] = Sign) do
    Inc(At);
end;

{ a code span ends at the next run of as many backticks }
procedure TInlineScan.FindCode;
begin
  SetLength(CodeEnd, Length(Text) + 1);
  if not Text.Contains('`') then
    Exit;
  var Runs:= TList<TPair<Integer, Integer>>.Create;
  var NoEnd:= TDictionary<Integer, Boolean>.Create;
  try
    var I:= 0;
    while I < Length(Text) do
      if Text.Chars[I] = '\' then
        Inc(I, 2)
      else if Text.Chars[I] = '`' then
      begin
        var From:= I;
        while (I < Length(Text)) and (Text.Chars[I] = '`') do
          Inc(I);
        Runs.Add(TPair<Integer, Integer>.Create(From, I - From));
      end
      else
        Inc(I);
    var R:= 0;
    while R < Runs.Count do
    begin
      var Size:= Runs[R].Value;
      var Last:= R + 1;
      if NoEnd.ContainsKey(Size) then
        Last:= Runs.Count;
      while (Last < Runs.Count) and (Runs[Last].Value <> Size) do
        Inc(Last);
      if Last < Runs.Count then
      begin
        CodeEnd[Runs[R].Key]:= Runs[Last].Key + Size;
        R:= Last + 1;
      end
      else
      begin
        NoEnd.AddOrSetValue(Size, True);
        Inc(R);
      end;
    end;
  finally
    NoEnd.Free;
    Runs.Free;
  end;
end;

function TInlineScan.IsBlank(pAt: Integer): Boolean;
begin
  Result:= (pAt < 0) or (pAt >= Length(Text)) or Text.Chars[pAt].IsWhiteSpace;
end;

function TInlineScan.IsLetter(pAt: Integer): Boolean;
begin
  Result:= (pAt >= 0) and (pAt < Length(Text)) and Text.Chars[pAt].IsLetterOrDigit;
end;

{ where the pair that opens at At closes; -1 = it is no pair. A search that failed once fails for every later place }
function TInlineScan.Closer(pSign: TPairSign): Integer;
begin
  Result:= -1;
  var Sign:= PAIR_SIGNS[pSign];
  var Size:= Length(Sign);
  var InWords:= Sign[1] = '_';
  if Missing[pSign] or IsBlank(At + Size) or (InWords and IsLetter(At - 1)) then
    Exit;
  var I:= At + Size;
  while I < Length(Text) do
  begin
    if CodeEnd[I] > 0 then
    begin
      I:= CodeEnd[I];
      Continue;
    end;
    if Text.Chars[I] = '\' then
    begin
      Inc(I, 2);
      Continue;
    end;
    if string.CompareOrdinal(Text, I, Sign, 0, Size) <> 0 then
    begin
      Inc(I);
      Continue;
    end;
    { ** inside *..* is another pair }
    var IsDouble:= (Size = 1) and (I + 1 < Length(Text)) and (Text.Chars[I + 1] = Sign[1]);
    { the last two of *** close **, the first one belongs to the pair inside }
    while (Size > 1) and (I + Size < Length(Text)) and (Text.Chars[I + Size] = Sign[1]) do
      Inc(I);
    if not IsDouble and (I > At + Size) and not IsBlank(I - 1) and not (InWords and IsLetter(I + Size)) then
      Exit(I);
    Inc(I, if IsDouble then 2 else Size);
  end;
  Missing[pSign]:= True;
end;

{ [label](target) or [label](target "title") at At }
function TInlineScan.TryLink(out pLabel, pTarget: string; out pEnd: Integer): Boolean;
begin
  pLabel:= '';
  pTarget:= '';
  pEnd:= 0;
  Result:= False;
  var Open:= 0;
  var I:= At;
  repeat
    if (I >= Length(Text)) or (I - At > MAX_LABEL) then
      Exit;
    if CodeEnd[I] > 0 then
    begin
      I:= CodeEnd[I];
      Continue;
    end;
    case Text.Chars[I] of
      '\': Inc(I);
      '[': Inc(Open);
      ']': Dec(Open);
    end;
    Inc(I);
  until Open = 0;
  if (I >= Length(Text)) or (Text.Chars[I] <> '(') then
    Exit;
  pLabel:= Text.Substring(At + 1, I - At - 2);
  Inc(I);
  var From:= I;
  Open:= 1;
  while (I < Length(Text)) and (I - From <= MAX_LABEL) do
  begin
    case Text.Chars[I] of
      '(': Inc(Open);
      ')': Dec(Open);
    end;
    if Open = 0 then
      Break;
    Inc(I);
  end;
  if Open > 0 then
    Exit;
  pTarget:= Text.Substring(From, I - From).Replace(LF, ' ').Trim;
  pEnd:= I + 1;
  { a title in quotes behind the address is not shown }
  if pTarget.StartsWith('<') and pTarget.Contains('>') then
    pTarget:= pTarget.Substring(1, pTarget.IndexOf('>') - 1)
  else if pTarget.EndsWith('"') and pTarget.Contains(' "') then
    pTarget:= pTarget.Substring(0, pTarget.IndexOf(' "')).Trim;
  Result:= True;
end;

{ ---------- the reader ---------- }

constructor TGuideReader.Create(const pHooks: TGuideHooks; pDropTitle: Boolean);
begin
  inherited Create;
  FHooks:= pHooks;
  FDropTitle:= pDropTitle;
  FOutside:= TRegEx.Create(RE_OUTSIDE_IN_BRACKETS, [roIgnoreCase]);
  FItem:= TRegEx.Create(RE_ITEM);
  FOut:= TStringBuilder.Create;
  FPlain:= TStringBuilder.Create;
  FAnchors:= TList<string>.Create;
  FUsed:= TDictionary<string, Integer>.Create;
end;

destructor TGuideReader.Destroy;
begin
  FUsed.Free;
  FAnchors.Free;
  FPlain.Free;
  FOut.Free;
  inherited Destroy;
end;

{ the one way a text of the guide gets into the page }
procedure TGuideReader.Say(const pText: string);
begin
  FOut.Append(HtmlEscape(pText));
  FPlain.Append(pText);
end;

procedure TGuideReader.Link(const pLink: TGuideLink; const pLabel: string; pLine, pDepth: Integer; pIsName: Boolean);
begin
  if pLink.Href <> '' then
    FOut.Append('<a href="').Append(HtmlEscape(pLink.Href)).Append(if pLink.IsOutside then '" rel="noopener noreferrer">' else '">');
  if not pIsName then
    Inlines(pLabel, pLine, pDepth + 1, False)
  else if (pLabel = '') and pLink.IsCode then
  begin
    FOut.Append('<code>');
    Say(pLink.Caption);
    FOut.Append('</code>');
  end
  else
    Say(if pLabel <> '' then pLabel else pLink.Caption);
  if pLink.Href <> '' then
    FOut.Append('</a>');
end;

{ writes what was read since the last call and goes on at pNext; what lies between the two is counted, not written }
procedure TGuideReader.Flush(var pScan: TInlineScan; pNext: Integer);
begin
  Say(pScan.Text.Substring(pScan.Unwritten, pScan.At - pScan.Unwritten));
  for var I:= pScan.At to pNext - 1 do
    if pScan.Text.Chars[I] = LF then
      Inc(pScan.Line);
  pScan.At:= pNext;
  pScan.Unwritten:= pNext;
end;

{ each of the next functions reads what may start at the place and answers whether it was there }
function TGuideReader.CodeSpan(var pScan: TInlineScan): Boolean;
begin
  var At:= pScan.At;
  var Next:= pScan.CodeEnd[At];
  Result:= Next > 0;
  if not Result then
    Exit;
  var Size:= 1;
  while pScan.Text.Chars[At + Size] = '`' do
    Inc(Size);
  var Code:= pScan.Text.Substring(At + Size, Next - Size - At - Size).Replace(LF, ' ');
  { one blank on both sides sets a backtick apart }
  if Code.StartsWith(' ') and Code.EndsWith(' ') and (Code.Trim <> '') then
    Code:= Code.Remove(Length(Code) - 1).Substring(1);
  Flush(pScan, Next);
  FOut.Append('<code>');
  Say(Code);
  FOut.Append('</code>');
end;

{ two blanks at the end of a line break it }
function TGuideReader.LineEnd(var pScan: TInlineScan): Boolean;
begin
  if (pScan.At - Length(HARD_BREAK) >= pScan.Unwritten) and
    (string.CompareOrdinal(pScan.Text, pScan.At - Length(HARD_BREAK), HARD_BREAK, 0, Length(HARD_BREAK)) = 0) then
  begin
    Flush(pScan, pScan.At);
    FOut.Append('<br>');
  end;
  Inc(pScan.Line);
  Inc(pScan.At);
  Result:= True;
end;

function TGuideReader.Escaped(var pScan: TInlineScan): Boolean;
begin
  var Next:= pScan.At + 1;
  if Next >= Length(pScan.Text) then
    Exit(False);
  var Sign:= pScan.Text.Chars[Next];
  if Sign = LF then
  begin
    Flush(pScan, Next);
    FOut.Append('<br>');
    Exit(True);
  end;
  Result:= Sign.IsPunctuation or Sign.IsSymbol;
  if Result then
  begin
    Flush(pScan, Next);
    Inc(pScan.At);  { the sign itself is the first of the next text }
  end;
end;

function TGuideReader.Entity(var pScan: TInlineScan): Boolean;
begin
  for var I:= Low(ENTITIES) to High(ENTITIES) do
    if pScan.Has(ENTITIES[I]) then
    begin
      Flush(pScan, pScan.At + Length(ENTITIES[I]));
      Say(ENTITY_TEXTS[I]);
      Exit(True);
    end;
  Result:= False;
end;

{ <https://address> }
function TGuideReader.OutsideLink(var pScan: TInlineScan): Boolean;
begin
  Result:= False;
  if not pScan.Links or not Assigned(FHooks.AddressLink) then
    Exit;
  var Outside:= FOutside.Match(pScan.Text.Substring(pScan.At, MAX_LABEL));
  Result:= Outside.Success;
  if Result then
  begin
    var Answer:= FHooks.AddressLink(Outside.Groups[1].Value, pScan.Line);
    Answer.Caption:= Outside.Groups[1].Value;
    Flush(pScan, pScan.At + Outside.Length);
    Link(Answer, '', pScan.Line, pScan.Depth, True);
  end;
end;

{ nothing is loaded; the reader sees what the picture would show }
function TGuideReader.Image(var pScan: TInlineScan): Boolean;
begin
  Result:= pScan.Has('![');
  if not Result then
    Exit;
  var Shown, Target: string;
  var Next: Integer;
  Inc(pScan.At);
  Result:= pScan.TryLink(Shown, Target, Next);
  Dec(pScan.At);
  if Result then
  begin
    Flush(pScan, Next);
    Say('[image' + (if Shown.Trim <> '' then ': ' + Shown else '') + ']');
  end;
end;

{ [[name]] or [[name|text]] }
function TGuideReader.NameLink(var pScan: TInlineScan): Boolean;
begin
  Result:= False;
  if not pScan.Has(NAME_OPEN) then
    Exit;
  var Inner:= pScan.Text.Substring(pScan.At + Length(NAME_OPEN), MAX_NAME);
  var Stop:= Inner.IndexOf(NAME_CLOSE);
  if (Stop <= 0) or Inner.Substring(0, Stop).Contains(LF) then
    Exit;
  Inner:= Inner.Substring(0, Stop);
  var Cut:= Inner.IndexOf('|');
  var Target:= (if Cut < 0 then Inner else Inner.Substring(0, Cut)).Trim;
  var Answer:= Default(TGuideLink);
  if pScan.Links and Assigned(FHooks.NameLink) then
    Answer:= FHooks.NameLink(Target, pScan.Line);
  if Answer.Caption = '' then
    Answer.Caption:= Target;
  Flush(pScan, pScan.At + Length(NAME_OPEN) + Stop + Length(NAME_CLOSE));
  Link(Answer, if Cut < 0 then '' else Inner.Substring(Cut + 1).Trim, pScan.Line, pScan.Depth, True);
  Result:= True;
end;

{ [text](address) }
function TGuideReader.AddressLink(var pScan: TInlineScan): Boolean;
begin
  var Shown, Target: string;
  var Next: Integer;
  Result:= pScan.Links and (pScan.Depth < MAX_INLINE_DEPTH) and pScan.TryLink(Shown, Target, Next);
  if not Result then
    Exit;
  var Line:= pScan.Line;
  var Answer:= Default(TGuideLink);
  if Assigned(FHooks.AddressLink) then
    Answer:= FHooks.AddressLink(Target, Line);
  Flush(pScan, Next);
  Link(Answer, Shown, Line, pScan.Depth, False);
end;

{ **bold** and its like }
function TGuideReader.Pair(var pScan: TInlineScan): Boolean;
begin
  if pScan.Depth < MAX_INLINE_DEPTH then
    for var Sign:= Low(TPairSign) to High(TPairSign) do
      if pScan.Has(PAIR_SIGNS[Sign]) then
      begin
        var Close:= pScan.Closer(Sign);
        if Close < 0 then
          Continue;
        var Size:= Length(PAIR_SIGNS[Sign]);
        var Start:= pScan.At + Size;
        var Line:= pScan.Line;
        Flush(pScan, Close + Size);
        FOut.Append('<').Append(PAIR_TAGS[Sign]).Append('>');
        Inlines(pScan.Text.Substring(Start, Close - Start), Line, pScan.Depth + 1, pScan.Links);
        FOut.Append('</').Append(PAIR_TAGS[Sign]).Append('>');
        Exit(True);
      end;
  Result:= False;
end;

procedure TGuideReader.Inlines(const pText: string; pLine, pDepth: Integer; pLinks: Boolean);
begin
  var Scan:= Default(TInlineScan);
  Scan.Text:= pText;
  Scan.Line:= pLine;
  Scan.Depth:= pDepth;
  Scan.Links:= pLinks;
  Scan.FindCode;
  while Scan.At < Length(pText) do
  begin
    var IsRead:= False;
    var IsRun:= False;
    case pText.Chars[Scan.At] of
      '`':
        begin
          IsRead:= CodeSpan(Scan);
          IsRun:= True;
        end;
      LF: IsRead:= LineEnd(Scan);
      '\': IsRead:= Escaped(Scan);
      '&': IsRead:= Entity(Scan);
      '<': IsRead:= OutsideLink(Scan);
      '!': IsRead:= Image(Scan);
      '[': IsRead:= NameLink(Scan) or AddressLink(Scan);
      '*', '_', '~':
        begin
          IsRead:= Pair(Scan);
          IsRun:= True;
        end;
    end;
    if IsRead then
      Continue;
    if IsRun then
      Scan.PassRun
    else
      Inc(Scan.At);
  end;
  Flush(Scan, Scan.At);
end;
procedure TGuideReader.Paragraph(const pText: string; pLine: Integer; pTight: Boolean);
begin
  if pText.Trim = '' then
    Exit;
  if not pTight then
    FOut.Append('<p>');
  Inlines(pText.TrimRight, pLine, 0, True);
  if not pTight then
    FOut.Append('</p>');
  FOut.Append(LF);
  FPlain.Append(LF);
end;

procedure TGuideReader.Heading(const pText: string; pLevel, pLine: Integer);
begin
  { the id needs the words, which are known after the text was written }
  var IsTitle:= FDropTitle and (pLevel = 1) and (FOut.Length = 0);
  var OutFrom:= FOut.Length;
  var PlainFrom:= FPlain.Length;
  Inlines(pText, pLine, 0, True);
  var Html:= FOut.ToString(OutFrom, FOut.Length - OutFrom);
  FOut.Length:= OutFrom;
  var Wanted:= GuideAnchor(FPlain.ToString(PlainFrom, FPlain.Length - PlainFrom));
  FPlain.Append(LF);
  var Seen:= 0;
  FUsed.TryGetValue(Wanted, Seen);
  var Id:= Wanted;
  while FUsed.ContainsKey(Id) do
  begin
    Inc(Seen);
    Id:= Wanted + '-' + IntToStr(Seen);
  end;
  FUsed.AddOrSetValue(Wanted, Seen);
  FUsed.AddOrSetValue(Id, 0);
  FAnchors.Add(Id);
  if IsTitle then
  begin
    FTitleAnchor:= Id;
    FDropTitle:= False;
    Exit;
  end;
  var Tag:= 'h' + IntToStr(Max(pLevel, TOP_HEADING));
  FOut.Append('<').Append(Tag).Append(' id="').Append(HtmlEscape(Id)).Append('">').Append(Html).Append('</').Append(Tag).Append('>').Append(LF);
end;

procedure TGuideReader.CodeBlock(const pLines: TArray<string>);
begin
  FOut.Append('<pre class="code">');
  { a browser drops the first line end of a pre }
  if (Length(pLines) > 0) and (pLines[0] = '') then
    FOut.Append(LF);
  Say(string.Join(LF, pLines));
  FOut.Append('</pre>').Append(LF);
  FPlain.Append(LF);
end;

{ each block function writes the block that starts at pAt and answers the line after it }
function TGuideReader.Fence(const pLines: TGuideLines; pAt: Integer): Integer;
begin
  var Sign, EndSign: Char;
  var Info, EndInfo: string;
  var Size:= FenceLength(pLines[pAt].Text, Sign, Info);
  var Indent:= IndentOf(pLines[pAt].Text);
  var Code:= TList<string>.Create;
  try
    Result:= pAt + 1;
    while Result < Length(pLines) do
    begin
      var S:= pLines[Result].Text;
      if (FenceLength(S, EndSign, EndInfo) >= Size) and (EndSign = Sign) and (EndInfo = '') then
        Break;
      Code.Add(S.Substring(Min(IndentOf(S), Indent)));
      Inc(Result);
    end;
    Inc(Result);
    var Mark:= Info.ToLowerInvariant.IndexOf(REGION_MARK);
    if (Mark >= 0) and Assigned(FHooks.Region) then
    begin
      var Html:= FHooks.Region(Info.Substring(Mark + Length(REGION_MARK)).Trim.Trim(['"', '''']), pLines[pAt].No);
      if Html <> '' then
      begin
        FOut.Append(Html);
        Exit;
      end;
    end;
    CodeBlock(Code.ToArray);
  finally
    Code.Free;
  end;
end;

function TGuideReader.IndentedCode(const pLines: TGuideLines; pAt: Integer): Integer;
begin
  var Code:= TList<string>.Create;
  try
    Result:= pAt;
    while (Result < Length(pLines)) and ((pLines[Result].Text.Trim = '') or (IndentOf(pLines[Result].Text) >= CODE_INDENT)) do
    begin
      Code.Add(pLines[Result].Text.Substring(CODE_INDENT));
      Inc(Result);
    end;
    while Code.Last.Trim = '' do
      Code.Delete(Code.Count - 1);
    CodeBlock(Code.ToArray);
  finally
    Code.Free;
  end;
end;

function TGuideReader.Quote(const pLines: TGuideLines; pAt, pDepth: Integer): Integer;
begin
  var Inner:= TList<TGuideLine>.Create;
  try
    Result:= pAt;
    while (Result < Length(pLines)) and pLines[Result].Text.TrimLeft.StartsWith('>') do
    begin
      var L:= pLines[Result];
      L.Text:= L.Text.TrimLeft.Substring(1);
      if L.Text.StartsWith(' ') then
        L.Text:= L.Text.Substring(1);
      Inner.Add(L);
      Inc(Result);
    end;
    FOut.Append('<blockquote>').Append(LF);
    Blocks(Inner.ToArray, pDepth + 1, False);
    FOut.Append('</blockquote>').Append(LF);
  finally
    Inner.Free;
  end;
end;

{ whether a line starts a block that ends the paragraph before it }
function StartsBlock(const pText: string): Boolean;
begin
  var Sign: Char;
  var Rest: string;
  var S:= pText.TrimLeft;
  Result:= (S = '') or S.StartsWith('>') or IsRule(S) or (HeadingLevel(pText, Rest) > 0) or (FenceLength(pText, Sign, Rest) > 0);
end;

function TGuideReader.List(const pLines: TGuideLines; pAt, pDepth: Integer): Integer;
begin
  var Items:= TObjectList<TList<TGuideLine>>.Create(True);
  try
    var First:= FItem.Match(pLines[pAt].Text);
    var IsOrdered:= First.Groups[G_NUMBER].Value <> '';
    var Offset:= 0;
    var IsLoose:= False;
    var AfterBlank:= False;
    Result:= pAt;
    while Result < Length(pLines) do
    begin
      var L:= pLines[Result];
      if L.Text.Trim = '' then
      begin
        AfterBlank:= True;
        Items.Last.Add(L);
        Inc(Result);
        Continue;
      end;
      if (Items.Count > 0) and (IndentOf(L.Text) >= Offset) then
        L.Text:= L.Text.Substring(Offset)
      else
      begin
        var Item:= FItem.Match(L.Text);
        var IsItem:= not IsRule(L.Text) and Item.Success and ((Item.Groups[G_NUMBER].Value <> '') = IsOrdered);
        if IsItem then
        begin
          var Gap:= Item.Groups[G_GAP].Length;
          Offset:= Item.Groups[G_INDENT].Length + Item.Groups[G_MARKER].Length + (if InRange(Gap, 1, CODE_INDENT) then Gap else 1);
          L.Text:= L.Text.Substring(Offset);
          Items.Add(TList<TGuideLine>.Create);
        end
        else if AfterBlank or StartsBlock(L.Text) or Item.Success then
          Break
        else
          L.Text:= L.Text.TrimLeft;  { a paragraph of the item that goes on at the margin }
      end;
      IsLoose:= IsLoose or AfterBlank;
      AfterBlank:= False;
      Items.Last.Add(L);
      Inc(Result);
    end;
    FOut.Append(if IsOrdered then '<ol' else '<ul');
    if IsOrdered and (StrToInt(First.Groups[G_NUMBER].Value) <> 1) then
      FOut.Append(' start="').Append(StrToInt(First.Groups[G_NUMBER].Value)).Append('"');
    FOut.Append('>').Append(LF);
    for var Item in Items do
    begin
      FOut.Append('<li>');
      Blocks(Item.ToArray, pDepth + 1, not IsLoose);
      FOut.Append('</li>').Append(LF);
    end;
    FOut.Append(if IsOrdered then '</ol>' else '</ul>').Append(LF);
  finally
    Items.Free;
  end;
end;

procedure TGuideReader.Row(const pLine: TGuideLine; const pTag: string; pCells: Integer);
begin
  var Cells:= CellsOf(pLine.Text);
  SetLength(Cells, Min(pCells, Length(Cells)));
  FOut.Append('<tr>');
  for var Cell in Cells do
  begin
    FOut.Append('<').Append(pTag).Append('>');
    Inlines(Cell, pLine.No, 0, True);
    FOut.Append('</').Append(pTag).Append('>');
    FPlain.Append(' ');
  end;
  FOut.Append('</tr>').Append(LF);
  FPlain.Append(LF);
end;

function TGuideReader.Table(const pLines: TGuideLines; pAt: Integer): Integer;
begin
  var Count:= Length(CellsOf(pLines[pAt].Text));
  FOut.Append('<table>').Append(LF);
  Row(pLines[pAt], 'th', Count);
  Result:= pAt + 2;
  while (Result < Length(pLines)) and pLines[Result].Text.Contains('|') do
  begin
    Row(pLines[Result], 'td', Count);
    Inc(Result);
  end;
  FOut.Append('</table>').Append(LF);
end;

procedure TGuideReader.Blocks(const pLines: TGuideLines; pDepth: Integer; pTight: Boolean);
begin
  var Text:= TStringBuilder.Create;
  try
    var TextLine:= 0;
    var NoCommentEnd:= False;

    var EndText: TProc:= procedure
      begin
        Paragraph(Text.ToString, TextLine, pTight);
        Text.Clear;
      end;

    var I:= 0;
    while I < Length(pLines) do
    begin
      var S:= pLines[I].Text;
      var Trimmed:= S.TrimLeft;
      var IsText:= Text.Length > 0;
      var Words, Info: string;
      var Sign: Char;
      if Trimmed = '' then
      begin
        EndText();
        Inc(I);
        Continue;
      end;
      if pDepth <= MAX_BLOCK_DEPTH then
      begin
        if not IsText and (IndentOf(S) >= CODE_INDENT) then
        begin
          I:= IndentedCode(pLines, I);
          Continue;
        end;
        if IsText and (UnderlineLevel(S) > 0) then
        begin
          var Title:= Text.ToString;
          Text.Clear;
          Heading(Title, UnderlineLevel(S), TextLine);
          Inc(I);
          Continue;
        end;
        if Trimmed.StartsWith(COMMENT_OPEN) and not NoCommentEnd then
        begin
          var Last:= I;
          while (Last < Length(pLines)) and not pLines[Last].Text.Contains(COMMENT_CLOSE) do
            Inc(Last);
          NoCommentEnd:= Last = Length(pLines);
          if not NoCommentEnd then
          begin
            EndText();
            I:= Last + 1;
            Continue;
          end;
        end;
        if FenceLength(S, Sign, Info) > 0 then
        begin
          EndText();
          I:= Fence(pLines, I);
          Continue;
        end;
        var Level:= HeadingLevel(S, Words);
        if Level > 0 then
        begin
          EndText();
          Heading(Words, Level, pLines[I].No);
          Inc(I);
          Continue;
        end;
        if IsRule(S) and (IndentOf(S) < CODE_INDENT) then
        begin
          EndText();
          FOut.Append('<hr>').Append(LF);
          Inc(I);
          Continue;
        end;
        if Trimmed.StartsWith('>') and (IndentOf(S) < CODE_INDENT) then
        begin
          EndText();
          I:= Quote(pLines, I, pDepth);
          Continue;
        end;
        { a number at the start of a line inside a text is a list only when it is 1 }
        var Item:= FItem.Match(S);
        if Item.Success and (not IsText or (Item.Groups[G_NUMBER].Value = '') or (Item.Groups[G_NUMBER].Value = '1')) then
        begin
          EndText();
          I:= List(pLines, I, pDepth);
          Continue;
        end;
        if not IsText and S.Contains('|') and (I + 1 < Length(pLines)) and IsTableLine(pLines[I + 1].Text) and (Length(CellsOf(S)) = Length(CellsOf(pLines[I + 1].Text))) then
        begin
          I:= Table(pLines, I);
          Continue;
        end;
      end;
      if IsText then
        Text.Append(LF)
      else
        TextLine:= pLines[I].No;
      Text.Append(Trimmed);
      Inc(I);
    end;
    EndText();
  finally
    Text.Free;
  end;
end;

{ the line after a front matter block, else 0 }
function AfterFrontMatter(const pLines: TArray<string>): Integer;
const
  MARK = '---';
begin
  Result:= 0;
  if (Length(pLines) = 0) or (pLines[0].TrimRight <> MARK) then
    Exit;
  for var I:= 1 to High(pLines) do
    if pLines[I].TrimRight = MARK then
      Exit(I + 1);
end;

function TGuideReader.Render(const pText: string): TGuideHtml;
begin
  var Raw:= pText.TrimLeft([#$FEFF]).Replace(#13#10, LF).Replace(#13, LF).Replace(#9, '    ').Split([LF]);
  var Lines: TGuideLines;
  SetLength(Lines, Length(Raw));
  var From:= AfterFrontMatter(Raw);
  for var I:= 0 to High(Raw) do
  begin
    Lines[I].Text:= if I < From then '' else Raw[I];
    Lines[I].No:= I + 1;
  end;
  Blocks(Lines, 0, False);
  Result.Html:= FOut.ToString;
  Result.Plain:= FPlain.ToString.Trim;
  Result.Anchors:= FAnchors.ToArray;
  Result.TitleAnchor:= FTitleAnchor;
end;

function RenderGuide(const pText: string; const pHooks: TGuideHooks; pDropTitle: Boolean): TGuideHtml;
begin
  var Reader:= TGuideReader.Create(pHooks, pDropTitle);
  try
    Result:= Reader.Render(pText);
  finally
    Reader.Free;
  end;
end;

end.
