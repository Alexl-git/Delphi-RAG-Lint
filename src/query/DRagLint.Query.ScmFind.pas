unit DRagLint.Query.ScmFind;

{ Structural search: runs one tree-sitter query over the parse of each file and lists the places it matches. The query runs as an
  external .scm rule does (DRagLint.Lint.QueryRules), so every predicate of rules\README.md works here too. A named pattern is a
  ready-made query, some with a second query for the part of the code the place must stand in. Reads files, writes nothing. }

interface

uses
  System.SysUtils;

type
  /// <summary>A query that does not compile, or names a predicate that does not exist.</summary>
  EScmQueryError = class(Exception);

  /// <summary>One place a query matched.</summary>
  TScmHit = record
    /// <summary>The file.</summary>
    Path: string;
    /// <summary>1-based line and character column of the first character.</summary>
    Line, Col: Integer;
    /// <summary>1-based line and character column behind the last character.</summary>
    EndLine, EndCol: Integer;
    /// <summary>The source line of the first character, trimmed.</summary>
    Text: string;
  end;

  /// <summary>What to search for.</summary>
  TScmSearch = record
    /// <summary>The query. The place of a match is its @warn capture, else its first capture.</summary>
    Query: string;
    /// <summary>When not empty: a query whose places are the parts of the code a match must lie in.</summary>
    Inside: string;
    /// <summary>When not empty: a query whose places are taken out of the answer.</summary>
    Without: string;
    /// <summary>When not empty: a name every file with a match must contain; other files are not parsed.</summary>
    FileText: string;
  end;

  /// <summary>The answer of one search.</summary>
  TScmReport = record
    /// <summary>The places, in the order of the files and then of the lines; never capped.</summary>
    Hits: TArray<TScmHit>;
    /// <summary>Files that were searched.</summary>
    FilesSearched: Integer;
    /// <summary>Files with at least one place.</summary>
    FilesWithHits: Integer;
    /// <summary>Searched files whose parse has errors: a place inside a broken part can be missing.</summary>
    ParseErrorFiles: TArray<string>;
    /// <summary>Files that are missing or cannot be read; nothing is known about them.</summary>
    UnreadableFiles: TArray<string>;
  end;

/// <summary>Builds the search of a ready-made pattern.</summary>
/// <param name="pPattern">call, call-inside-except, call-inside-finally, call-inside-loop, call-inside-with or assignment; the case does not matter.</param>
/// <param name="pName">The bare name of the routine or variable; '' = any.</param>
/// <param name="pSearch">The search; undefined when the result is False.</param>
/// <param name="pError">Why there is no search; '' on success.</param>
/// <returns>False for an unknown pattern and for a name that is not one identifier.</returns>
function TryScmPattern(const pPattern, pName: string; out pSearch: TScmSearch; out pError: string): Boolean;

/// <summary>Runs a search over files.</summary>
/// <param name="pSearch">The queries.</param>
/// <param name="pFiles">The files, in the order of the answer.</param>
/// <returns>Every place once.</returns>
/// <exception cref="EScmQueryError">The query does not compile; the message names line and column and shows the place.</exception>
/// <remarks>The query is compiled before the first file is read. Uses the process-wide parse cache (the code of inactive
/// conditional branches is blank when preprocessing is set up there) and empties it. Not thread-safe.</remarks>
function FindScm(const pSearch: TScmSearch; const pFiles: TArray<string>): TScmReport;

implementation

uses
  System.StrUtils
, System.Character
, System.Generics.Collections
, System.Generics.Defaults
, System.Math
, System.RegularExpressions
, TreeSitter
, TreeSitterLib
, TreeSitter.Query
, DRagLint.Core.Encoding
, DRagLint.Core.Model
, DRagLint.Diagnostics.ParseCache
, DRagLint.Lint.QueryRules
, DRagLint.Parser.Delphi13
  ;

type
  TScmPattern = record
    Name  : string; { what --pattern takes }
    Calls : Boolean; { True = calls, False = assignments }
    Inside: string; { TScmSearch.Inside }
  end;

const
  MIN_INDEX_TEXT = 3; { TSourceTextIndex answers for three characters and more }
  MAX_ASCII = 127;
  { `except` / `finally` are fields of the try node: the statements behind the keyword. Only the first handler carries the field,
    so handlers and their else are named themselves. A for loop evaluates its bounds and its list once, so only its body
    counts; while and repeat evaluate the condition on every pass. }
  PATTERNS: array[0..5] of TScmPattern = (
    (Name: 'call'; Calls: True; Inside: ''),
    (Name: 'call-inside-except'; Calls: True; Inside: '(try except: (_) @warn) (exceptionHandler) @warn (exceptionElse) @warn'),
    (Name: 'call-inside-finally'; Calls: True; Inside: '(try finally: (_) @warn)'),
    (Name: 'call-inside-loop'; Calls: True; Inside: '(while) @warn (repeat) @warn (for body: (_) @warn) (foreach body: (_) @warn)'),
    (Name: 'call-inside-with'; Calls: True; Inside: '(with body: (_) @warn)'),
    (Name: 'assignment'; Calls: False; Inside: ''));
  { Any call: with brackets, or a name that is a whole statement. }
  ANY_CALL = '(exprCall) @warn (statement [(identifier) (exprDot) (exprTpl) (inherited)] @warn)';
  ANY_ASSIGNMENT = '(assignment) @warn';
  { A call of one name; each NAME_TEST mark becomes the test of the name. The last two are a qualified name and an inherited one used as a
    value: `X := TFoo.Create` has no brackets, and the syntax does not tell it from a property. }
  NAMED_CALL =
    '((exprCall entity: (identifier) @warn) {n})' + #10 +
    '((exprCall entity: (exprDot rhs: (identifier) @warn)) {n})' + #10 +
    '((exprTpl entity: (identifier) @warn) {n})' + #10 +
    '((exprTpl entity: (exprDot rhs: (identifier) @warn)) {n})' + #10 +
    '((statement (identifier) @warn) {n})' + #10 +
    '((exprDot rhs: (identifier) @warn) @c {n} (#not-parent? @c "assignment" "lhs"))' + #10 +
    '((inherited (identifier) @warn) @c {n} (#not-parent? @c "assignment" "lhs"))';
  { `@Obj.Method` takes the address and calls nothing. }
  ADDRESS_TAKEN = '((exprUnary operator: (kAt) operand: (exprDot rhs: (identifier) @warn)) {n})';
  NAMED_ASSIGNMENT =
    '((assignment lhs: (identifier) @warn) {n})' + #10 +
    '((assignment lhs: (exprDot rhs: (identifier) @warn)) {n})' + #10 +
    '((assignment lhs: (exprSubscript entity: (identifier) @warn)) {n})' + #10 +
    '((assignment lhs: (exprSubscript entity: (exprDot rhs: (identifier) @warn))) {n})' + #10 +
    '((assignment lhs: (varAssignDef (identifier) @warn)) {n})';

{ What --pattern accepts, for the message of a wrong one. }
function ScmPatternNames: string;
begin
  Result:= '';
  for var P: TScmPattern in PATTERNS do Result:= Result + (if Result = '' then '' else ', ') + P.Name;
end;

function IsIdentifier(const pName: string): Boolean;
begin
  Result:= (pName <> '') and not pName[1].IsDigit;
  for var C: Char in pName do Result:= Result and (C.IsLetterOrDigit or (C = '_'));
end;

function TryScmPattern(const pPattern, pName: string; out pSearch: TScmSearch; out pError: string): Boolean;
begin
  pSearch:= Default(TScmSearch);
  pError:= '';
  for var P: TScmPattern in PATTERNS do
  begin
    if not SameText(P.Name, pPattern) then Continue;
    pSearch.Inside:= P.Inside;
    if pName = '' then
    begin
      pSearch.Query:= if P.Calls then ANY_CALL else ANY_ASSIGNMENT;
      Exit(True);
    end;
    var Bare: string:= if pName[1] = '&' then pName.Substring(1) else pName;
    if not IsIdentifier(Bare) then
    begin
      pError:= Format('--name "%s" is not one identifier: give the bare name, such as Free', [pName]);
      Exit(False);
    end;
    var Test: string:= Format('(#match? @warn "(?i)^&?%s$")', [Bare]);
    pSearch.Query:= (if P.Calls then NAMED_CALL else NAMED_ASSIGNMENT).Replace('{n}', Test);
    if P.Calls then pSearch.Without:= ADDRESS_TAKEN.Replace('{n}', Test);
    pSearch.FileText:= Bare;
    Exit(True);
  end;
  pError:= Format('unknown --pattern "%s" (%s)', [pPattern, ScmPatternNames]);
  Result:= False;
end;

{ The message for a fault at a byte offset of the query: line, column, what is wrong, the line and a mark under the place. }
function QueryFault(const pQuery: string; pByteOffset: Integer; const pWhat: string): string;
begin
  var Bytes: TBytes:= TEncoding.UTF8.GetBytes(pQuery);
  var Before: string:= TEncoding.UTF8.GetString(Bytes, 0, Min(pByteOffset, Length(Bytes)));
  var LineStart: Integer:= Before.LastIndexOf(#10) + 1;
  var LineNo: Integer:= Before.CountChar(#10) + 1;
  var Col: Integer:= Before.Length - LineStart;
  var LineText: string:= pQuery.Substring(LineStart).Split([#10])[0].TrimRight.Replace(#9, ' ');
  Result:= Format('line %d, column %d of the query: %s', [LineNo, Col + 1, pWhat]) + sLineBreak +
    '  ' + LineText + sLineBreak + '  ' + StringOfChar(' ', Col) + '^';
end;

{ The word of the query at a byte offset. }
function WordAt(const pQuery: string; pByteOffset: Integer): string;
begin
  var Bytes: TBytes:= TEncoding.UTF8.GetBytes(pQuery);
  var From: Integer:= Min(pByteOffset, Length(Bytes));
  Result:= TRegEx.Match(TEncoding.UTF8.GetString(Bytes, From, Length(Bytes) - From), '^[@#]?[\w.?!-]+').Value;
end;

{ The query compiled as a rule; the caller owns it. Raises EScmQueryError. }
function CompileScm(const pQuery: string): TQueryRule; // dl:ok function-result-not-set@efc3 -- REVIEWED 2026-12-25: RaiseOuterException never returns
var
  ErrOff : UInt32       ;
  ErrType: TTSQueryError;
begin
  if Trim(pQuery) = '' then raise EScmQueryError.Create('the query is empty');
  ErrOff:= 0;
  ErrType:= Default(TTSQueryError);
  var Query: TTSQuery:= TTSQuery.Create(tree_sitter_delphi13, pQuery, ErrOff, ErrType);
  try
    if Query.Query = nil then
    begin
      var What: string;
      case ErrType of
        TSQueryErrorNodeType : What:= Format('unknown node kind "%s"', [WordAt(pQuery, ErrOff)]);
        TSQueryErrorField    : What:= Format('unknown field "%s"', [WordAt(pQuery, ErrOff)]);
        TSQueryErrorCapture  : What:= Format('unknown capture "%s"', [WordAt(pQuery, ErrOff)]);
        TSQueryErrorStructure: What:= 'this shape cannot occur in Delphi code';
      else
        What:= 'syntax error';
      end;
      raise EScmQueryError.Create(QueryFault(pQuery, ErrOff, What));
    end;
    if Query.PatternCount = 0 then raise EScmQueryError.Create('the query holds no pattern');
    for var P: Integer:= 0 to Integer(Query.PatternCount) - 1 do
    begin
      var Captured: Boolean:= False;
      for var C: Integer:= 0 to Integer(Query.CaptureCount) - 1 do
        Captured:= Captured or (Query.QuantifierForCapture(P, C) <> TSQuantifierZero);
      if not Captured then
        raise EScmQueryError.Create(QueryFault(pQuery, Query.StartByteForPattern(P),
          'this pattern has no capture, so it names no place: write a name behind the node, such as (with) @here'));
    end;
  except
    Query.Free;
    raise;
  end;
  try
    Result:= TQueryRule.CreateCompiled(pQuery, '', '', Query, ErrOff, ErrType); { owns Query from here on, also when it raises }
  except
    on E: Exception do
    begin
      { it compiled, so only a predicate name is left to refuse }
      var Named: TMatch:= TRegEx.Match(E.Message, '"(#[^"]+)"');
      var Name: string:= if Named.Success then Named.Groups[1].Value else '';
      var At: Integer:= pQuery.IndexOf(Name);
      if (Name = '') or (At < 0) then Exception.RaiseOuterException(EScmQueryError.Create(E.Message));
      Exception.RaiseOuterException(EScmQueryError.Create(QueryFault(pQuery, TEncoding.UTF8.GetByteCount(pQuery.Substring(0, At)),
        Format('unknown predicate "%s"', [Name]))));
    end;
  end;
end;

function ComparePlaces(pLine1, pCol1, pLine2, pCol2: Integer): Integer;
begin
  Result:= CompareValue(pLine1, pLine2);
  if Result = 0 then Result:= CompareValue(pCol1, pCol2);
end;

function SamePlace(const pA, pB: TLintFinding): Boolean;
begin
  Result:= (ComparePlaces(pA.StartLine, pA.StartCol, pB.StartLine, pB.StartCol) = 0) and
    (ComparePlaces(pA.EndLine, pA.EndCol, pB.EndLine, pB.EndCol) = 0);
end;

function LiesIn(const pPlace: TLintFinding; const pParts: TArray<TLintFinding>): Boolean;
begin
  for var Part: TLintFinding in pParts do
    if (ComparePlaces(Part.StartLine, Part.StartCol, pPlace.StartLine, pPlace.StartCol) <= 0) and
      (ComparePlaces(pPlace.EndLine, pPlace.EndCol, Part.EndLine, Part.EndCol) <= 0) then Exit(True);
  Result:= False;
end;

{ The lines of a source text as the parser counts them: a lone CR ends a line too. }
function SourceLines(const pBytes: TBytes): TArray<string>;
begin
  Result:= TEncoding.UTF8.GetString(pBytes).Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
end;

type
  { One search: the compiled queries and the answer so far. }
  TScmRun = class
  strict private
    FQuery, FInside, FWithout: TQueryRule;
    FFileText: string; { lower case; '' = every file is parsed }
    function MayMatch(const pBytes: TBytes): Boolean;
    function PlacesIn(const pFile: string; const pParsed: TParsedFile): TArray<TLintFinding>;
  public
    Report: TScmReport;
    constructor Create(const pSearch: TScmSearch);
    destructor Destroy; override;
    procedure SearchFile(const pFile: string);
  end;

constructor TScmRun.Create(const pSearch: TScmSearch);
begin
  inherited Create;
  FQuery:= CompileScm(pSearch.Query);
  if pSearch.Inside <> '' then FInside:= CompileScm(pSearch.Inside);
  if pSearch.Without <> '' then FWithout:= CompileScm(pSearch.Without);
  FFileText:= (if pSearch.FileText <> '' then pSearch.FileText else FQuery.RequiredText).ToLower;
  if FFileText.Length < MIN_INDEX_TEXT then FFileText:= '';
  for var C: Char in FFileText do
    if Ord(C) > MAX_ASCII then
    begin
      FFileText:= '';
      Break;
    end;
end;

destructor TScmRun.Destroy;
begin
  FWithout.Free;
  FInside.Free;
  FQuery.Free;
  inherited Destroy;
end;

{ Asked on the text before inactive branches are blanked: it holds everything the parser will see, so False is certain. }
function TScmRun.MayMatch(const pBytes: TBytes): Boolean;
begin
  if FFileText = '' then Exit(True);
  var Index: TSourceTextIndex:= TSourceTextIndex.Create(pBytes);
  try
    Result:= Index.Contains(FFileText);
  finally
    Index.Free;
  end;
end;

function TScmRun.PlacesIn(const pFile: string; const pParsed: TParsedFile): TArray<TLintFinding>;
begin
  var Root: TTSNode:= pParsed.Tree.RootNode;
  Result:= FQuery.Run(Root, pParsed.Src, pFile, nil, pParsed.RawSrc);
  if Result = nil then Exit;
  var Parts, Taken: TArray<TLintFinding>;
  if FInside <> nil then Parts:= FInside.Run(Root, pParsed.Src, pFile, nil, pParsed.RawSrc);
  if FWithout <> nil then Taken:= FWithout.Run(Root, pParsed.Src, pFile, nil, pParsed.RawSrc);
  TArray.Sort<TLintFinding>(Result, TComparer<TLintFinding>.Construct(
    function(const pA, pB: TLintFinding): Integer
    begin
      Result:= ComparePlaces(pA.StartLine, pA.StartCol, pB.StartLine, pB.StartCol);
      if Result = 0 then Result:= ComparePlaces(pA.EndLine, pA.EndCol, pB.EndLine, pB.EndCol);
    end));
  var Used: Integer:= 0;
  for var Place: TLintFinding in Result do
  begin
    if (Used > 0) and SamePlace(Result[Used - 1], Place) then Continue; { two patterns, or two ways to match one }
    if (FInside <> nil) and not LiesIn(Place, Parts) then Continue;
    var Drop: Boolean:= False;
    for var T: TLintFinding in Taken do Drop:= Drop or SamePlace(T, Place);
    if Drop then Continue;
    Result[Used]:= Place;
    Inc(Used);
  end;
  SetLength(Result, Used);
end;

procedure TScmRun.SearchFile(const pFile: string);
begin
  var Bytes: TBytes;
  if not FileExists(pFile) or not TryReadSourceBytes(pFile, Bytes) then
  begin
    Report.UnreadableFiles:= Report.UnreadableFiles + [pFile];
    Exit;
  end;
  Inc(Report.FilesSearched);
  if not MayMatch(EnsureUtf8Bytes(Bytes)) then Exit;
  TAstParseCache.Clear;
  var Parsed: TParsedFile:= TAstParseCache.Get(pFile);
  if Parsed.Tree = nil then
  begin
    Dec(Report.FilesSearched);
    Report.UnreadableFiles:= Report.UnreadableFiles + [pFile];
    Exit;
  end;
  if Parsed.Tree.RootNode.HasError then Report.ParseErrorFiles:= Report.ParseErrorFiles + [pFile];
  var Places: TArray<TLintFinding>:= PlacesIn(pFile, Parsed);
  if Places = nil then Exit;
  Inc(Report.FilesWithHits);
  var Lines: TArray<string>:= SourceLines(Parsed.RawSrc);
  for var Place: TLintFinding in Places do
  begin
    var Hit: TScmHit:= Default(TScmHit);
    Hit.Path:= pFile;
    Hit.Line:= Place.StartLine;
    Hit.Col:= Place.StartCol;
    Hit.EndLine:= Place.EndLine;
    Hit.EndCol:= Place.EndCol;
    if InRange(Hit.Line, 1, Length(Lines)) then Hit.Text:= Lines[Hit.Line - 1].Trim;
    Report.Hits:= Report.Hits + [Hit];
  end;
end;

function FindScm(const pSearch: TScmSearch; const pFiles: TArray<string>): TScmReport;
begin
  var Run: TScmRun:= TScmRun.Create(pSearch);
  try
    for var F: string in pFiles do Run.SearchFile(F);
    Result:= Run.Report;
  finally
    Run.Free;
    TAstParseCache.Clear;
  end;
end;

end.