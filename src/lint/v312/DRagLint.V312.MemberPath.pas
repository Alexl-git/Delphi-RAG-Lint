unit DRagLint.V312.MemberPath;

{ drag-lint 2.12, lane SQL312: which member of an object a statement writes or reads.
  The flow rows of the index say "FConn was written" for `FConn.ConnectionString := X`; the member stands only in the source line. The
  taint walk asks here for the names after the field and whether two of them can show the same value.
  Pure text functions: nothing here needs an index. }

interface

type
  /// <summary>One name after the object: `.Text`, `.Items[0]`, `[2]`.</summary>
  TMemberStep = record
    /// <summary>Lower case; '[' for an index on the object itself.</summary>
    Name: string;
    /// <summary>1-based place of the name.</summary>
    Line, Col: Integer;
    /// <summary>True when arguments in parentheses follow: a method.</summary>
    IsCall: Boolean;
  end;

/// <summary>The names after an object in the source.</summary>
/// <param name="pLines">The lines of the file.</param>
/// <param name="pLine">1-based line of the object's name.</param>
/// <param name="pCol">1-based column of the object's name.</param>
/// <param name="pName">The object's name.</param>
/// <returns>nil when the object is used as a whole, when it stands in a type cast, or when the name does not stand at that place.</returns>
function MembersAfter(const pLines: TArray<string>; pLine, pCol: Integer; const pName: string): TArray<TMemberStep>;

/// <summary>Can two different members of a library class show the same value?</summary>
/// <param name="pWritten">Lower-case name of the member that got the value.</param>
/// <param name="pRead">The member that is read.</param>
/// <returns>True for `Text` and `Lines`, for `URL` and `Host`, and for a method that is not known to read something else.</returns>
function ShowsSameValue(const pWritten: string; const pRead: TMemberStep): Boolean;

/// <summary>The accessor a property declares.</summary>
/// <param name="pLines">The lines of the file.</param>
/// <param name="pLine">1-based line of the property.</param>
/// <param name="pWrite">True for the write accessor.</param>
/// <returns>Lower-case name; '' when the declaration does not name one.</returns>
function AccessorOf(const pLines: TArray<string>; pLine: Integer; pWrite: Boolean): string;

/// <summary>The places of a name in one statement, right of its assignment sign.</summary>
/// <param name="pLines">The lines of the file.</param>
/// <param name="pLine">1-based line the statement starts on.</param>
/// <param name="pName">The name.</param>
/// <returns>Line and Col of every place; the other fields are not set.</returns>
function PlacesInStatement(const pLines: TArray<string>; pLine: Integer; const pName: string): TArray<TMemberStep>;

implementation

uses
  System.SysUtils,
  System.Math,
  System.StrUtils,
  System.RegularExpressions,
  DRagLint.Core.Encoding,
  DRagLint.Core.NameRegEx;

const
  MAX_LINES = 12;
  WHOLE_INDEX = '[';
  { the members of a list, an edit or a value holder that show one text }
  TEXT_FAMILY: array[0..32] of string = ('text', 'lines', 'strings', 'items', 'item', 'values', 'value', 'valuefromindex', 'names', 'keynames', 'objects', 'commatext', 'delimitedtext',
    'seltext', 'edittext', 'editingtext', 'editvalue', 'editingvalue', 'keyvalue', 'caption', 'asstring', 'aswidestring', 'asansistring', 'asvariant', 'data', 'datastring', 'content',
    'bytes', 'memory', 'xml', 'json', 'html', WHOLE_INDEX);
  { the parts of an address or a file name }
  ADDRESS_FAMILY: array[0..23] of string = ('url', 'uri', 'baseurl', 'host', 'hostname', 'port', 'path', 'query', 'params', 'document', 'username', 'password', 'scheme', 'protocol', 'fragment',
    'filename', 'name', 'fullname', 'directory', 'dir', 'folder', 'initialdir', 'files', 'drive');
  { an SQL text and its forms }
  SQL_FAMILY: array[0..7] of string = ('sql', 'commandtext', 'selectsql', 'filter', 'serverfilter', 'macros', 'params', 'parameters');
  { they read the rows of a data set, never the text that opened it }
  ROW_READS: array[0..9] of string = ('fieldbyname', 'fields', 'fieldvalues', 'findfield', 'recordcount', 'fieldcount', 'eof', 'bof', 'active', 'recno');

{ The place after white space, over line ends. }
procedure SkipBlank(const pLines: TArray<string>; var pLine, pCol: Integer);
begin
  while pLine <= Length(pLines) do
  begin
    var Text:= pLines[pLine - 1];
    while (pCol <= Length(Text)) and (Text[pCol] <= ' ') do
      Inc(pCol);
    if pCol <= Length(Text) then
      Exit;
    Inc(pLine);
    pCol:= 1;
  end;
end;

function CharAt(const pLines: TArray<string>; pLine, pCol: Integer): Char;
begin
  Result:= #0;
  if InRange(pLine, 1, Length(pLines)) and InRange(pCol, 1, Length(pLines[pLine - 1])) then
    Result:= pLines[pLine - 1][pCol];
end;

{ From an opening bracket to the place after the one that closes it. }
procedure SkipBrackets(const pLines: TArray<string>; var pLine, pCol: Integer);
begin
  var Depth:= 0;
  var IsText: Boolean:= False;
  var Last:= pLine + MAX_LINES;
  repeat
    var C:= CharAt(pLines, pLine, pCol);
    if C = '''' then
      IsText:= not IsText
    else if not IsText and CharInSet(C, ['(', '[']) then
      Inc(Depth)
    else if not IsText and CharInSet(C, [')', ']']) then
      Dec(Depth);
    Inc(pCol);
    if C = #0 then
    begin
      IsText:= False;
      Inc(pLine);
      pCol:= 1;
    end;
  until (Depth = 0) or (pLine > Length(pLines)) or (pLine > Last);
end;

function NameAt(const pLines: TArray<string>; pLine, pCol: Integer): string;
begin
  Result:= '';
  var Last:= pCol;
  while IsNameChar(CharAt(pLines, pLine, Last)) do
    Inc(Last);
  if Last > pCol then
    Result:= Copy(pLines[pLine - 1], pCol, Last - pCol);
end;

function MembersAfter(const pLines: TArray<string>; pLine, pCol: Integer; const pName: string): TArray<TMemberStep>;
begin
  Result:= nil;
  if not SameText(NameAt(pLines, pLine, pCol), pName) then
    Exit;
  var Line:= pLine;
  var Col:= pCol + Length(pName);
  while Length(Result) < MAX_LINES do
  begin
    SkipBlank(pLines, Line, Col);
    var C:= CharAt(pLines, Line, Col);
    if C = '^' then
    begin
      Inc(Col);
      Continue;
    end;
    if CharInSet(C, ['(', '[']) then
    begin
      if Result <> nil then
        Result[High(Result)].IsCall:= Result[High(Result)].IsCall or (C = '(')
      else
      begin
        var Index:= Default(TMemberStep);
        Index.Name:= WHOLE_INDEX;
        Index.Line:= Line;
        Index.Col:= Col;
        Result:= [Index];
      end;
      SkipBrackets(pLines, Line, Col);
      Continue;
    end;
    if (C <> '.') or (CharAt(pLines, Line, Col + 1) = '.') then
      Exit;
    Inc(Col);
    SkipBlank(pLines, Line, Col);
    var Step:= Default(TMemberStep);
    Step.Name:= LowerCase(NameAt(pLines, Line, Col));
    Step.Line:= Line;
    Step.Col:= Col;
    if Step.Name = '' then
      Exit;
    Inc(Col, Length(Step.Name));
    Result:= Result + [Step];
  end;
end;

function ShowsSameValue(const pWritten: string; const pRead: TMemberStep): Boolean;
  function InBoth(const pFamily: array of string): Boolean;
  begin
    Result:= MatchStr(pWritten, pFamily) and MatchStr(pRead.Name, pFamily);
  end;
begin
  if MatchStr(pRead.Name, ROW_READS) then
    Exit(False);
  Result:= pRead.IsCall or (pRead.Name = 'tostring') or InBoth(TEXT_FAMILY) or InBoth(ADDRESS_FAMILY) or InBoth(SQL_FAMILY);
end;

function AccessorOf(const pLines: TArray<string>; pLine: Integer; pWrite: Boolean): string;
begin
  Result:= '';
  var Parts: TArray<string>:= nil;
  for var I:= Max(pLine, 1) to Min(pLine + MAX_LINES, Length(pLines)) do
  begin
    Parts:= Parts + [pLines[I - 1].Split(['//'])[0]];
    if pLines[I - 1].Contains(';') then
      Break;
  end;
  var Match:= TRegEx.Match(string.Join(' ', Parts), if pWrite then '\bwrite\s+(\w+)\s*(?:;|\w)' else '\bread\s+(\w+)\s*(?:;|\w)', [roIgnoreCase]);
  if Match.Success then
    Result:= LowerCase(Match.Groups[1].Value);
end;

function PlacesInStatement(const pLines: TArray<string>; pLine: Integer; const pName: string): TArray<TMemberStep>;
begin
  Result:= nil;
  var Start:= 0;
  var Name:= TRegEx.Create('(?<![\w.])' + pName + '\b', [roIgnoreCase]);
  for var I:= Max(pLine, 1) to Min(pLine + MAX_LINES, Length(pLines)) do
  begin
    var Text:= pLines[I - 1];
    if I = pLine then
      Start:= Pos(':=', Text);
    for var Match in Name.Matches(Text) do
      if (I > pLine) or (Match.Index > Start) then
      begin
        var Place:= Default(TMemberStep);
        Place.Line:= I;
        Place.Col:= Match.Index;
        Result:= Result + [Place];
      end;
    if Text.Contains(';') then
      Break;
  end;
end;

end.