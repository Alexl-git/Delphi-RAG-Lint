unit DRagLint.V311.MessageText;

{ drag-lint 2.11, rules about messages: the text a call shows. Literals, constants and resource strings of any unit of the project are put
  together; what the source does not show is marked. }

interface

uses
  DRagLint.V270.Support;

const
  /// <summary>A call is not looked at beyond this many lines.</summary>
  CALL_LINES = 25;

type
  /// <summary>The text of an argument.</summary>
  TMessageWords = record
    /// <summary>Every part is a literal or a constant.</summary>
    IsWhole: Boolean;
    /// <summary>The end of the text is known.</summary>
    EndKnown: Boolean;
    /// <summary>The text; line ends are blanks, a part that is not known is %s.</summary>
    Words: string;
  end;

  /// <summary>Reads the texts of calls.</summary>
  /// <remarks>Not thread-safe.</remarks>
  TMessageText = class
  strict private
    FIndex: TIndexReader; { not owned }
    { the call that is looked at }
    FPath: string;
    FLine: Integer;
    function Read(const pExpression: string): TMessageWords;
    function ConstantOf(const pName: string; out pText: string): Boolean;
  public
    /// <summary>Makes a reader.</summary>
    /// <param name="pIndex">The index of the project; not owned, must live longer.</param>
    constructor Create(const pIndex: TIndexReader);
    /// <summary>The text of one argument.</summary>
    /// <param name="pPath">The unit with the call, as the index names it.</param>
    /// <param name="pLine">The line of the call.</param>
    /// <param name="pExpression">The argument as CallArguments gives it.</param>
    /// <returns>The text; PChar(..), _(..) and the pattern of Format(..) count as the text inside them.</returns>
    function TextOf(const pPath: string; pLine: Integer; const pExpression: string): TMessageWords;
  end;

/// <summary>The arguments of a call.</summary>
/// <param name="pText">Source text that starts behind the name of the routine; comments are taken out.</param>
/// <returns>The arguments as written, without blanks around; nil when there is no opening bracket or no closing one.</returns>
function CallArguments(const pText: string): TArray<string>;

/// <summary>The parts of `'a' + B + 'c'` outside brackets.</summary>
/// <param name="pExpression">The expression, without comments.</param>
/// <returns>The parts in order, each without blanks around it.</returns>
function PartsOf(const pExpression: string): TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Character,
  System.RegularExpressions, DRagLint.Core.NameRegEx;

const
  LINE_ENDS: array[0..4] of string = ('sLineBreak', 'CRLF', 'CR', 'LF', 'NewLine');
  { the index shortens a long value, so only the place of the constant is taken from it }
  SQL_CONSTANT = 'SELECT d.path, s.start_line FROM refs r JOIN files f ON f.id = r.file_id JOIN symbols s ON s.id = r.symbol_id JOIN files d ON d.id = s.file_id ' +
    'WHERE f.path = :p0 AND r.start_line BETWEEN :p1 AND :p2 AND r.name_text = :p3 COLLATE NOCASE AND s.kind = ''const'' LIMIT 1';
{ The end of the literal that starts at pFrom, the place behind its last quote. }
function EndOfLiteral(const pText: string; pFrom: Integer): Integer;
begin
  Result:= pFrom + 1;
  while Result <= Length(pText) do
  begin
    if pText[Result] = '''' then
      if (Result < Length(pText)) and (pText[Result + 1] = '''') then
        Inc(Result)
      else
        Exit(Result + 1);
    Inc(Result);
  end;
end;

{ Comments become blanks; a literal that looks like one stays. }
function WithoutComments(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '(''(?:[^''\r\n]|'''')*'')|\{[^}]*\}|\(\*.*?\*\)|//[^\r\n]*', '$1', [roSingleLine]);
end;

function CallArguments(const pText: string): TArray<string>;
begin
  Result:= nil;
  var Text:= WithoutComments(pText);
  var At:= 1;
  while (At <= Length(Text)) and Text[At].IsWhiteSpace do
    Inc(At);
  if (At > Length(Text)) or (Text[At] <> '(') then
    Exit;
  Inc(At);
  var Depth:= 0;
  var Start:= At;
  while At <= Length(Text) do
  begin
    case Text[At] of
      '''':
        begin
          At:= EndOfLiteral(Text, At);
          Continue;
        end;
      '(', '[': Inc(Depth);
      ']': Dec(Depth);
      ')':
        if Depth = 0 then
          Exit(Result + [Copy(Text, Start, At - Start).Trim])
        else
          Dec(Depth);
      ',':
        if Depth = 0 then
        begin
          Result:= Result + [Copy(Text, Start, At - Start).Trim];
          Start:= At + 1;
        end;
    end;
    Inc(At);
  end;
  Result:= nil;
end;

function PartsOf(const pExpression: string): TArray<string>;
begin
  Result:= nil;
  var At:= 1;
  var Start:= 1;
  var Depth:= 0;
  while At <= Length(pExpression) do
  begin
    case pExpression[At] of
      '''':
        begin
          At:= EndOfLiteral(pExpression, At);
          Continue;
        end;
      '(', '[': Inc(Depth);
      ')', ']': Dec(Depth);
      '+':
        if Depth = 0 then
        begin
          Result:= Result + [Copy(pExpression, Start, At - Start).Trim];
          Start:= At + 1;
        end;
    end;
    Inc(At);
  end;
  Result:= Result + [Copy(pExpression, Start, MaxInt).Trim];
end;

{ `'Don''t'#13#10'go'` as text; line ends and other control characters are blanks. False when it is more than literals. }
function LiteralOf(const pPart: string; out pText: string): Boolean;
const
  FIRST_PRINTABLE = 32;
begin
  pText:= '';
  Result:= pPart <> '';
  var Coded:= TRegEx.Create('^#(\$[0-9A-Fa-f]+|\d+)');
  var At:= 1;
  while At <= Length(pPart) do
    if pPart[At] = '''' then
    begin
      var Behind:= EndOfLiteral(pPart, At);
      pText:= pText + Copy(pPart, At + 1, Behind - At - 2).Replace('''''', '''');  // dl:ok concat-in-loop@546c -- REVIEWED 2026-12-27 UIRULES311: a short text of one message or one form, a handful of passes
      At:= Behind;
    end
    else if pPart[At] = '#' then
    begin
      var Match:= Coded.Match(Copy(pPart, At, MaxInt));
      if not Match.Success then
        Exit(False);
      var Code:= StrToIntDef(Match.Groups[1].Value, 0);
      pText:= pText + (if Code < FIRST_PRINTABLE then ' ' else Char(Code));  // dl:ok concat-in-loop@c4a7 -- REVIEWED 2026-12-27 UIRULES311: a short text of one message or one form, a handful of passes
      Inc(At, Match.Length);
    end
    else if pPart[At].IsWhiteSpace then
      Inc(At)
    else
      Exit(False);
end;

constructor TMessageText.Create(const pIndex: TIndexReader);
begin
  inherited Create;
  FIndex:= pIndex;
end;

function TMessageText.TextOf(const pPath: string; pLine: Integer; const pExpression: string): TMessageWords;
begin
  FPath:= pPath;
  FLine:= pLine;
  Result:= Read(pExpression);
end;

{ The value of the constant the index binds the name to at this call. }
function TMessageText.ConstantOf(const pName: string; out pText: string): Boolean;
begin
  pText:= '';
  var Query:= FIndex.Open(SQL_CONSTANT, [FPath, FLine, FLine + CALL_LINES, pName]);
  try
    if Query.Eof then
      Exit(False);
    var Line:= Query.Fields[1].AsInteger;
    var Source:= WithoutComments(FIndex.TextOf(Query.Fields[0].AsString).RawOf(Line, Line + CALL_LINES));
    var Match:= TRegEx.Match(Source, '\b' + pName + '\b[^=;'']*=((?:''(?:[^''\r\n]|'''')*''|[^;''])*);', [roIgnoreCase]);
    Result:= Match.Success;
    if not Result then
      Exit;
    for var Part in PartsOf(Match.Groups[1].Value.Trim) do
    begin
      var Value: string;
      if MatchText(Part, LINE_ENDS) then
        Value:= ' '
      else if not LiteralOf(Part, Value) then
        Exit(False);
      pText:= pText + Value;  // dl:ok concat-in-loop@ae29 -- REVIEWED 2026-12-27 UIRULES311: a short text of one message or one form, a handful of passes
    end;
  finally
    Query.Free;
  end;
end;

{ PChar(..), _(..) and the pattern of Format(..) count as the text inside them. }
function TMessageText.Read(const pExpression: string): TMessageWords;
const
  WRAPPED = '^(?:\w+\.)?(PChar|PWideChar|PAnsiChar|string|_|gettext|Translate)\s*\((.*)\)$';
  FORMATTED = '^(?:\w+\.)?Format\s*(\(.*\))$';
begin
  Result:= Default(TMessageWords);
  Result.IsWhole:= True;
  var Wrapped_:= TRegEx.Create(WRAPPED, [roIgnoreCase, roSingleLine]);
  var Formatted_:= TRegEx.Create(FORMATTED, [roIgnoreCase, roSingleLine]);
  var Named:= TRegEx.Create('^(?:\w+\.)?\w+$');
  for var Part in PartsOf(pExpression) do
  begin
    Result.EndKnown:= True;
    var Literal: string;
    if LiteralOf(Part, Literal) then
    begin
      Result.Words:= Result.Words + Literal;
      Continue;
    end;
    if MatchText(Part, LINE_ENDS) then
    begin
      Result.Words:= Result.Words + ' ';
      Continue;
    end;
    var Match:= Wrapped_.Match(Part);
    var Inner:= '';
    if Match.Success then
      Inner:= Match.Groups[2].Value
    else
    begin
      Match:= Formatted_.Match(Part);
      if Match.Success then
      begin
        var Arguments:= CallArguments(Match.Groups[1].Value);
        if Arguments <> nil then
          Inner:= Arguments[0];
      end;
    end;
    if Inner <> '' then
    begin
      var Deep:= Read(Inner);
      Result.Words:= Result.Words + Deep.Words;
      Result.IsWhole:= Result.IsWhole and Deep.IsWhole;
      Result.EndKnown:= Deep.EndKnown;
    end
    else if Named.IsMatch(Part) and ConstantOf(Part.Substring(Part.LastIndexOf('.') + 1), Literal) then
      Result.Words:= Result.Words + Literal
    else
    begin
      { a name or a call: some text the source does not show }
      Result.Words:= Result.Words + '%s';
      Result.IsWhole:= False;
      Result.EndKnown:= False;
    end;
  end;
end;

end.
