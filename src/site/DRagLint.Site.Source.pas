unit DRagLint.Site.Source;

{ The source text the pages of `site` show: the statement of a call site as an example, and a whole unit as highlighted
  HTML. A file that changed after it was indexed is not shown: the line numbers of the index belong to the older text. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>One place that uses a routine or property.</summary>
  TSiteCallSite = record
    /// <summary>The routine that holds the place.</summary>
    CallerQName: string;
    /// <summary>The full path of its source file.</summary>
    Path: string;
    /// <summary>The line of the call, from 1.</summary>
    Line: Integer;
    /// <summary>The statement; '' until SiteExamples fills it.</summary>
    Code: string;
  end;

  /// <summary>The source files of an index as they were indexed.</summary>
  /// <remarks>Reads each file once and keeps it, so one instance serves one site build. Not thread-safe.</remarks>
  TSiteSources = class
  strict private
    FStore: ISymbolStore;
    FFiles: TDictionary<string, TArray<string>>;
    FChanged: TDictionary<string, Boolean>;
    function HasChanged(const APath: string): Boolean;
  public
    /// <summary>Reads nothing yet.</summary>
    /// <param name="AStore">The index; must not be nil.</param>
    constructor Create(const AStore: ISymbolStore);
    /// <summary>Frees the texts.</summary>
    destructor Destroy; override;
    /// <summary>The lines of a source file.</summary>
    /// <param name="APath">The path as the index holds it.</param>
    /// <returns>The lines; nil when the file is gone, cannot be read or changed after it was indexed.</returns>
    function Lines(const APath: string): TArray<string>;
  end;

  /// <summary>Answers the page of an identifier in a source text.</summary>
  /// <param name="ALine">The line, from 1.</param>
  /// <param name="AColumn">The column, from 1.</param>
  /// <param name="AName">The identifier as written.</param>
  /// <returns>The address, not escaped; '' = no link.</returns>
  TSiteTokenLink = reference to function(ALine, AColumn: Integer; const AName: string): string;

const
  /// <summary>Examples per routine at most.</summary>
  SITE_MAX_EXAMPLES = 3;

/// <summary>Picks call sites that show how a routine or property is used.</summary>
/// <param name="ASources">The source files.</param>
/// <param name="AName">The bare name of the routine.</param>
/// <param name="AOwnPath">The file that declares it: its places come last.</param>
/// <param name="ASites">The resolved call sites.</param>
/// <returns>SITE_MAX_EXAMPLES at most, each with its statement; one per file first, no statement twice. A statement over
/// five lines, a cut one and a bare inherited call are left out.</returns>
function SiteExamples(const ASources: TSiteSources; const AName, AOwnPath: string;
  const ASites: TArray<TSiteCallSite>): TArray<TSiteCallSite>;

/// <summary>A Pascal source text as HTML lines, one element per line with the id L and its number.</summary>
/// <param name="ALines">The text.</param>
/// <param name="ALink">Asked for each identifier; nil = no links.</param>
/// <returns>The lines; k = reserved word, c = comment, d = directive, s = string.</returns>
function HighlightSource(const ALines: TArray<string>; const ALink: TSiteTokenLink): string;

implementation

uses
  System.Math
  , System.RegularExpressions
  , System.StrUtils
  , System.SysUtils
  , DRagLint.Core.Encoding
  , DRagLint.Index.Freshness
  , DRagLint.Site.Html
  ;

type
  { the rounds of the choice }
  TSiteRound = (srOtherFile, srOtherFileAgain, srOwnFile);

const
  LF = #10;
  { call sites looked at for one routine }
  MAX_SITES = 40;
  MAX_STATEMENT_LINES = 5;
  MAX_LINES_ABOVE = 3;
  MAX_WIDTH = 160;
  RE_STRING = '''[^'']*''';
  RE_TAIL_COMMENT = '\s*(//.*|\{[^}]*\}|\(\*.*?\*\))\s*$';
  TOKEN_START = 3;
  RE_OPENS_BLOCK = '(?i)(^|\W)(begin|then|else|do|of|try|finally|except|repeat|var|const|initialization|finalization)$';
  RE_CLOSES_BLOCK = '(?i)^\s*(end|else|until|except|finally)\b';

  STATEMENT_WORDS: array of string = ['and', 'array', 'as', 'asm', 'begin', 'case', 'class', 'const', 'constructor',
    'destructor', 'dispinterface', 'div', 'do', 'downto', 'else', 'end', 'except', 'exports', 'file', 'finalization', 'finally',
    'for', 'function', 'goto', 'if', 'implementation', 'in', 'inherited', 'initialization', 'inline', 'interface', 'is', 'label'];
  STATEMENT_WORDS_2: array of string = ['library', 'mod', 'nil', 'not', 'object', 'of', 'or', 'packed', 'procedure', 'program',
    'property', 'raise', 'record', 'repeat', 'resourcestring', 'set', 'shl', 'shr', 'string', 'then', 'threadvar', 'to', 'try',
    'type', 'unit', 'until', 'uses', 'var', 'while', 'with', 'xor'];

{ TSiteSources }

function TSiteSources.HasChanged(const APath: string): Boolean;
begin
  if not Assigned(FChanged) then
  begin
    FChanged:= TDictionary<string, Boolean>.Create;
    for var LPath: string in ChangedFilePaths(FStore) do FChanged.AddOrSetValue(LowerCase(LPath), True);
  end;
  Result:= FChanged.ContainsKey(LowerCase(APath));
end;

constructor TSiteSources.Create(const AStore: ISymbolStore);
begin
  inherited Create;
  FStore:= AStore;
  FFiles:= TDictionary<string, TArray<string>>.Create;
end;

destructor TSiteSources.Destroy;
begin
  FChanged.Free;
  FFiles.Free;
  inherited Destroy;
end;

function TSiteSources.Lines(const APath: string): TArray<string>;
begin
  if FFiles.TryGetValue(LowerCase(APath), Result) then Exit;
  Result:= nil;
  if FileExists(APath) and not HasChanged(APath) then Result:= ReadSourceFileLines(APath);
  FFiles.Add(LowerCase(APath), Result);
end;

{ the line without a comment at its end }
function CodeOf(const ALine: string): string;
begin
  Result:= TRegEx.Replace(ALine, RE_TAIL_COMMENT, '').TrimRight;
end;

function EndsStatement(const ACode: string): Boolean;
begin
  Result:= (ACode.Trim = '') or ACode.EndsWith(';') or ACode.EndsWith(':') or TRegEx.IsMatch(ACode, RE_OPENS_BLOCK);
end;

function IsBalanced(const ACode: string): Boolean;
begin
  var LDepth: Integer:= 0;
  for var LChar: Char in TRegEx.Replace(ACode, RE_STRING, '') do
    case LChar of
      '(', '[': Inc(LDepth);
      ')', ']': Dec(LDepth);
    else
      Continue;
    end;
  Result:= LDepth = 0;
end;

{ the lines moved left by their common indent }
function Outdent(const ALines: TArray<string>): string;
begin
  var LIndent: Integer:= MaxInt;
  for var LLine: string in ALines do
    if LLine.Trim <> '' then LIndent:= Min(LIndent, Length(LLine) - Length(LLine.TrimLeft));
  var LMoved: TArray<string>:= nil;
  for var LLine: string in ALines do LMoved:= LMoved + [LLine.Substring(LIndent)];
  Result:= string.Join(LF, LMoved);
end;

{ the whole statement around a line; '' when it is long, cut or shows nothing }
function StatementAt(const ALines: TArray<string>; ALine: Integer; const AName: string): string;
begin
  Result:= '';
  if (ALine < 1) or (ALine > Length(ALines)) then Exit;
  if not TRegEx.IsMatch(ALines[ALine - 1], '(?i)(^|\W)' + TRegEx.Escape(AName) + '(\W|$)') then Exit;
  var LFirst: Integer:= ALine - 1;
  while (LFirst > 0) and not EndsStatement(CodeOf(ALines[LFirst - 1])) do
  begin
    Dec(LFirst);
    if ALine - 1 - LFirst > MAX_LINES_ABOVE then Exit;
  end;
  var LClosesBlock: TRegEx:= TRegEx.Create(RE_CLOSES_BLOCK);
  var LCode: TArray<string>:= nil;
  var LLast: Integer:= LFirst;
  repeat
    if (LLast > High(ALines)) or (Length(LCode) = MAX_STATEMENT_LINES) or (Length(ALines[LLast]) > MAX_WIDTH) then Exit;
    LCode:= LCode + [CodeOf(ALines[LLast].Replace(#9, '  '))];
    Inc(LLast);
  until (LLast >= ALine) and (EndsStatement(LCode[High(LCode)]) or
    (LLast <= High(ALines)) and LClosesBlock.IsMatch(ALines[LLast]));
  var LText: string:= Outdent(LCode);
  if IsBalanced(LText) and not StartsText('inherited', LText) then Result:= LText;
end;

function SiteExamples(const ASources: TSiteSources; const AName, AOwnPath: string;
  const ASites: TArray<TSiteCallSite>): TArray<TSiteCallSite>;
var
  LFound: TArray<TSiteCallSite>;
  LPicked: TArray<TSiteCallSite>;

  procedure Take(ARound: TSiteRound);
  begin
    for var LSite: TSiteCallSite in LFound do
    begin
      if Length(LPicked) = SITE_MAX_EXAMPLES then Exit;
      if SameText(LSite.Path, AOwnPath) <> (ARound = srOwnFile) then Continue;
      var LKnown: Boolean:= False;
      for var LTaken: TSiteCallSite in LPicked do
        LKnown:= LKnown or SameText(LTaken.Code, LSite.Code) or (ARound = srOtherFile) and SameText(LTaken.Path, LSite.Path);
      if not LKnown then LPicked:= LPicked + [LSite];
    end;
  end;

begin
  LFound:= nil;
  LPicked:= nil;
  for var I: Integer:= 0 to High(ASites) do
  begin
    if I = MAX_SITES then Break;
    var LSite: TSiteCallSite:= ASites[I];
    LSite.Code:= StatementAt(ASources.Lines(LSite.Path), LSite.Line, AName);
    if LSite.Code <> '' then LFound:= LFound + [LSite];
  end;
  for var LRound: TSiteRound:= Low(TSiteRound) to High(TSiteRound) do Take(LRound);
  Result:= LPicked;
end;

type
  { what a line starts in: code, or a comment or text block of an earlier line }
  TSourceState = (ssCode, ssBrace, ssParen, ssText);

  TSourceWriter = class
  strict private
    FOut: TStringBuilder;
    FLink: TSiteTokenLink;
    FWords: TDictionary<string, Boolean>;
    FState: TSourceState;
    FIsDirective: Boolean;
    FLine: string;
    FNumber: Integer;
    FAt: Integer;
    procedure Span(const AClass: string; AUpTo: Integer);
    procedure Block(const AClose: string; AFrom: Integer);
    procedure Text;
    procedure Word;
    procedure Token;
  public
    constructor Create(const ALink: TSiteTokenLink);
    destructor Destroy; override;
    procedure Line(const AText: string);
    function Html: string;
  end;

const
  LETTERS = ['A'..'Z', 'a'..'z', '_', '&'];
  DIGITS = ['0'..'9'];
  TEXT_BLOCK = '''''''';

constructor TSourceWriter.Create(const ALink: TSiteTokenLink);
begin
  inherited Create;
  FLink:= ALink;
  FOut:= TStringBuilder.Create;
  FWords:= TDictionary<string, Boolean>.Create;
  for var LWord: string in STATEMENT_WORDS do FWords.AddOrSetValue(LWord, True);
  for var LWord: string in STATEMENT_WORDS_2 do FWords.AddOrSetValue(LWord, True);
end;

destructor TSourceWriter.Destroy;
begin
  FWords.Free;
  FOut.Free;
  inherited Destroy;
end;

{ writes the line from FAt up to and without AUpTo }
procedure TSourceWriter.Span(const AClass: string; AUpTo: Integer);
begin
  var LText: string:= HtmlEscape(Copy(FLine, FAt, AUpTo - FAt));
  FOut.Append(if AClass = '' then LText else '<span class="' + AClass + '">' + LText + '</span>');
  FAt:= AUpTo;
end;

{ a comment that may go on in the next line; the search for its end starts at AFrom }
procedure TSourceWriter.Block(const AClose: string; AFrom: Integer);
begin
  var LEnd: Integer:= Pos(AClose, FLine, AFrom);
  Span(if FIsDirective then 'd' else 'c', if LEnd = 0 then Length(FLine) + 1 else LEnd + Length(AClose));
  if LEnd > 0 then FState:= ssCode;
end;

{ a quoted text, or the first line of a text block }
procedure TSourceWriter.Text;
begin
  if Copy(FLine, FAt).TrimRight = TEXT_BLOCK then
  begin
    FState:= ssText;
    Span('s', Length(FLine) + 1);
    Exit;
  end;
  var LEnd: Integer:= Pos('''', FLine, FAt + 1);
  Span('s', if LEnd = 0 then Length(FLine) + 1 else LEnd + 1);
end;

procedure TSourceWriter.Word;
begin
  var LEnd: Integer:= FAt + 1;
  while (LEnd <= Length(FLine)) and CharInSet(FLine[LEnd], LETTERS + DIGITS) do Inc(LEnd);
  var LName: string:= Copy(FLine, FAt, LEnd - FAt);
  if FWords.ContainsKey(LowerCase(LName)) then
  begin
    Span('k', LEnd);
    Exit;
  end;
  var LUrl: string:= if Assigned(FLink) then FLink(FNumber, FAt, LName) else '';
  if LUrl <> '' then FOut.Append('<a href="').Append(HtmlEscape(LUrl)).Append('">');
  Span('', LEnd);
  if LUrl <> '' then FOut.Append('</a>');
end;

procedure TSourceWriter.Token;
begin
  var LRest: string:= Copy(FLine, FAt, TOKEN_START);
  FIsDirective:= LRest.StartsWith('{$') or LRest.StartsWith('(*$');
  if LRest.StartsWith('//') then Span('c', Length(FLine) + 1)
  else if LRest.StartsWith('{') then
  begin
    FState:= ssBrace;
    Block('}', FAt + 1);
  end
  else if LRest.StartsWith('(*') then
  begin
    FState:= ssParen;
    Block('*)', FAt + 2);
  end
  else if LRest.StartsWith('''') then Text
  else if CharInSet(FLine[FAt], LETTERS) then Word
  else
  begin
    { a number keeps its letters: $FF and 1e3 are no identifiers }
    var LEnd: Integer:= FAt + 1;
    if CharInSet(FLine[FAt], DIGITS + ['$']) then
      while (LEnd <= Length(FLine)) and CharInSet(FLine[LEnd], LETTERS + DIGITS) do Inc(LEnd);
    Span('', LEnd);
  end;
end;

procedure TSourceWriter.Line(const AText: string);
begin
  Inc(FNumber);
  FLine:= AText;
  FAt:= 1;
  FOut.Append('<span id="L').Append(FNumber).Append('">');
  while FAt <= Length(FLine) do
    case FState of  // dl:ok repeated-type-switch@d348 -- REVIEWED 2026-12-25: the other FState fields belong to other classes with other types
      ssBrace: Block('}', FAt);
      ssParen: Block('*)', FAt);
      ssText:
      begin
        var LIsEnd: Boolean:= FLine.TrimLeft.StartsWith(TEXT_BLOCK);
        Span('s', if LIsEnd then Pos(TEXT_BLOCK, FLine) + Length(TEXT_BLOCK) else Length(FLine) + 1);
        if LIsEnd then FState:= ssCode;
      end;
    else
      Token;
    end;
  FOut.Append('</span>').Append(LF);
end;

function TSourceWriter.Html: string;
begin
  Result:= FOut.ToString;
end;

function HighlightSource(const ALines: TArray<string>; const ALink: TSiteTokenLink): string;
begin
  var LWriter: TSourceWriter:= TSourceWriter.Create(ALink);
  try
    for var LLine: string in ALines do LWriter.Line(LLine);
    Result:= LWriter.Html;
  finally
    LWriter.Free;
  end;
end;

end.
