unit DRagLint.Analysis.BuilderText;

{ 2.9 W56: what a call of TStringBuilder.Append is given. Twenty-odd overloads share the name and the library store answers
  for all of them at once, so a text appended to a builder of the routine read as "may call anything" (Append(TObject)
  calls a virtual ToString) and as "writes global state" (Append(Boolean) fills the lists of the true / false words).
  Text only: no database, no file. The caller types the names. }

interface

uses
  System.SysUtils;

type
  /// <summary>A name that is one operand of a call's argument.</summary>
  /// <remarks>For <c>A.B(X)[1]</c> it is the LAST component, <c>B</c>: its type decides.</remarks>
  TArgAtom = record
    /// <summary>The name as written.</summary>
    Name       : string;
    /// <summary>1-based line of the name.</summary>
    Line       : Integer;
    /// <summary>1-based column of the name.</summary>
    Col        : Integer;
    /// <summary>A receiver stands before it.</summary>
    IsQualified: Boolean;
    /// <summary>An argument list follows it.</summary>
    IsCall     : Boolean;
    /// <summary>A subscript follows it.</summary>
    IsIndexed  : Boolean;
  end;

/// <summary>Whether every argument of a call is built only from literals, numbers and names joined by <c>+ - * / div
/// mod</c> and parentheses, so that the types of the names alone decide the types of the arguments.</summary>
/// <param name="ALines">The lines of the unit.</param>
/// <param name="ALine">1-based line of the callee name.</param>
/// <param name="AColAfter">1-based column behind the callee name.</param>
/// <param name="AAtoms">The names, in order; empty when the answer is False.</param>
/// <returns>True for such an argument list, an empty one and none at all. False for a comparison, a set or array
/// constructor, a dereference, an address, a type argument, <c>if .. then .. else</c>, a member of a literal, a compiler
/// directive in the list, and a list longer than <c>CMaxArgListLines</c> lines.</returns>
/// <remarks>What stands inside the parentheses or brackets behind a name is skipped: its calls have refs of their own.</remarks>
function ReadPlainArguments(const ALines: TArray<string>; ALine, AColAfter: Integer; out AAtoms: TArray<TArgAtom>): Boolean;

/// <summary>Whether a value of the declared type is a text, a character or a number of the language.</summary>
/// <param name="AType">The type as declared, a default value may follow.</param>
/// <returns>False for Boolean, Variant, every class, record, enumeration, array and alias: only the built-in names
/// count.</returns>
function IsPlainValueType(const AType: string): Boolean;

/// <summary>Whether a value of the declared type is a text, so that <c>S[I]</c> is a character.</summary>
/// <param name="AType">The type as declared.</param>
/// <returns>True for the built-in string types and the pointers to characters.</returns>
function IsPlainTextType(const AType: string): Boolean;

/// <summary>The result type a stored signature declares.</summary>
/// <param name="ASignature">For example <c>(const S: string): Integer</c>.</param>
/// <returns>The type, '' when the signature has none.</returns>
function ReturnTypeOf(const ASignature: string): string;

/// <summary>The receiver at the start of a chain of appends.</summary>
/// <param name="AReceiver">For example <c>B.Append('a').AppendLine</c>.</param>
/// <returns><c>B</c>: every Append, AppendLine and AppendFormat behind it is taken off; any other text comes back
/// trimmed.</returns>
/// <remarks>Right only when each of these calls is the one of System.SysUtils.TStringBuilder, which returns its receiver:
/// the caller checks that.</remarks>
function AppendChainRoot(const AReceiver: string): string;

/// <summary>Whether a local variable holds, wherever the routine uses it, a string builder the routine itself made with
/// <c>TStringBuilder.Create</c>, or nil, and nobody else gets to see it.</summary>
/// <param name="ALines">The lines of the unit.</param>
/// <param name="AImplStart">1-based line of the implementation heading.</param>
/// <param name="AImplEnd">1-based last line of the implementation.</param>
/// <param name="AName">The bare name of the variable, any case.</param>
/// <returns>True when the name is assigned at least once and only from <c>TStringBuilder.Create</c> or nil, and otherwise
/// only declared, followed by a member or passed to <c>FreeAndNil</c>. False when it is copied, returned, passed on,
/// addressed, used in a <c>with</c> or declared <c>absolute</c>.</returns>
/// <remarks>The caller checks that <c>TStringBuilder</c> is the class of System.SysUtils. The exact class is then known, so
/// its virtual <c>ToString</c> and destructor are known too.</remarks>
function IsOwnBuilder(const ALines: TArray<string>; AImplStart, AImplEnd: Integer; const AName: string): Boolean;

implementation

uses
  System.Math,
  System.StrUtils,
  System.RegularExpressions,
  DRagLint.Analysis.Purity;  // dl:ok uses-global-census@d28b -- REVIEWED 2026-12-27 INT29: one constant, the longest argument list both units read; a copy could drift apart

const
  TEXT_TYPES: array[0..9] of string = ('string', 'unicodestring', 'ansistring', 'widestring', 'rawbytestring', 'utf8string',
    'shortstring', 'pchar', 'pwidechar', 'pansichar');
  VALUE_TYPES: array[0..25] of string = ('char', 'widechar', 'ansichar', 'integer', 'cardinal', 'int64', 'uint64', 'nativeint',
    'nativeuint', 'smallint', 'shortint', 'byte', 'word', 'longint', 'longword', 'fixedint', 'fixeduint', 'int8', 'uint8',
    'int16', 'uint16', 'double', 'single', 'extended', 'real', 'currency');

type
  { The masked text behind the callee name and a reading position in it. }
  TArgReader = record
  strict private
    FText  : string;
    FPos   : Integer;
    FStarts: TArray<Integer>;   { where each line starts in FText }
    FLine  : Integer;           { 1-based line of FStarts[0] }
    FCol   : Integer;           { column of FText[1] }
    FAtoms : TArray<TArgAtom>;
    function Peek: Char;
    function Take(const APattern: string; out AText: string): Boolean;
    function SkipBracketed: Boolean;
    function ReadName: Boolean;
    function ReadOperand: Boolean;
    function ReadSum: Boolean;
  public
    function Load(const ALines: TArray<string>; ALine, AColAfter: Integer): Boolean;
    function ReadList: Boolean;
    property Atoms: TArray<TArgAtom> read FAtoms;
  end;

{ Fills FText up to the bracket that closes the list. }
function TArgReader.Load(const ALines: TArray<string>; ALine, AColAfter: Integer): Boolean;
begin
  FText:= '';
  FPos:= 1;
  FStarts:= nil;
  FAtoms:= nil;
  FLine:= ALine;
  FCol:= AColAfter;
  Result:= False;
  if (ALine < 1) or (ALine > Length(ALines)) then Exit;
  { no list: `B.AppendLine;` }
  if not StartsStr('(', TrimLeft(Copy(ALines[ALine - 1], AColAfter, MaxInt))) then Exit(True);
  var InBrace: Boolean:= False;
  var InParen: Boolean:= False;
  var Depth: Integer:= 0;
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= ALine to Min(ALine + CMaxArgListLines - 1, Length(ALines)) do
    begin
      var From: Integer:= if I = ALine then AColAfter else 1;
      var Part: string:= Copy(MaskLineKeepingColumns(ALines[I - 1], InBrace, InParen), From, MaxInt);
      FStarts:= FStarts + [Text.Length + 1];
      var Raw: string:= Copy(ALines[I - 1], From, MaxInt);
      if Raw.Contains('{$') or Raw.Contains('(*$') then Exit;
      for var K: Integer:= 1 to Length(Part) do
      begin
        if Part[K] = '(' then Inc(Depth) else if Part[K] = ')' then Dec(Depth);
        Result:= (Part[K] = ')') and (Depth = 0);
        if not Result then Continue;
        Text.Append(Copy(Part, 1, K));
        FText:= Text.ToString;
        Exit;
      end;
      Text.Append(Part).Append(' ');
    end;
  finally
    Text.Free;
  end;
end;
{ The next character that is no blank, #0 at the end. }
function TArgReader.Peek: Char;
begin
  while (FPos <= Length(FText)) and (FText[FPos] <= ' ') do Inc(FPos);
  Result:= if FPos <= Length(FText) then FText[FPos] else #0;
end;

function TArgReader.Take(const APattern: string; out AText: string): Boolean;
begin
  Peek;
  var M: TMatch:= TRegEx.Match(Copy(FText, FPos, MaxInt), '^(' + APattern + ')', [roIgnoreCase]);
  Result:= M.Success;
  AText:= if Result then M.Value else '';
  if Result then Inc(FPos, M.Length);
end;

{ Moves behind the bracket that closes the one at the reading position. }
function TArgReader.SkipBracketed: Boolean;
begin
  var Depth: Integer:= 0;
  while FPos <= Length(FText) do
  begin
    if CharInSet(FText[FPos], ['(', '[']) then Inc(Depth)
    else if CharInSet(FText[FPos], [')', ']']) then Dec(Depth);
    Inc(FPos);
    if Depth = 0 then Exit(True);
  end;
  Result:= False;
end;

function TArgReader.ReadName: Boolean;
begin
  var Atom: TArgAtom:= Default(TArgAtom);
  while Take('&?[A-Z_]\w*', Atom.Name) do
  begin
    var At: Integer:= FPos - Length(Atom.Name);
    var Row: Integer:= High(FStarts);
    while FStarts[Row] > At do Dec(Row);
    Atom.Line:= FLine + Row;
    Atom.Col:= At - FStarts[Row] + (if Row = 0 then FCol else 1);
    Atom.IsCall:= Peek = '(';
    if Atom.IsCall and not SkipBracketed then Exit(False);
    Atom.IsIndexed:= Peek = '[';
    if Atom.IsIndexed and not SkipBracketed then Exit(False);
    if CharInSet(Peek, ['(', '[', '^']) then Exit(False);
    if Peek <> '.' then
    begin
      FAtoms:= FAtoms + [Atom];
      Exit(True);
    end;
    Inc(FPos);
    Atom:= Default(TArgAtom);
    Atom.IsQualified:= True;
  end;
  Result:= False;
end;

function TArgReader.ReadOperand: Boolean;
begin
  var Ignored: string;
  while CharInSet(Peek, ['+', '-']) do Inc(FPos);
  case Peek of
    '(':
      begin
        Inc(FPos);
        Result:= ReadSum and (Peek = ')');
        Inc(FPos);
      end;
    '''', '#': Result:= Take('(''[^'']*''|#\$?[0-9A-F]+)+', Ignored);
    '0'..'9' : Result:= Take('\d+(\.\d+)?(E[+-]?\d+)?', Ignored);
    '$'      : Result:= Take('\$[0-9A-F]+', Ignored);
  else
    Exit(ReadName);
  end;
  { a member of a literal or of an expression in parentheses }
  Result:= Result and not CharInSet(Peek, ['.', '[', '^']);
end;

function TArgReader.ReadSum: Boolean;
begin
  var Ignored: string;
  repeat
    Result:= ReadOperand;
  until not Result or not Take('[-+*/]|div\b|mod\b', Ignored);
end;

function TArgReader.ReadList: Boolean;
begin
  if Peek = #0 then Exit(True);
  Inc(FPos);
  if Peek = ')' then Exit(True);
  repeat
    Result:= ReadSum;
    var Closing: Char:= Peek;
    if Closing = ')' then Exit;
    Result:= Result and (Closing = ',');
    Inc(FPos);
  until not Result;
end;

function ReadPlainArguments(const ALines: TArray<string>; ALine, AColAfter: Integer; out AAtoms: TArray<TArgAtom>): Boolean;
begin
  var Reader: TArgReader;
  Result:= Reader.Load(ALines, ALine, AColAfter) and Reader.ReadList;
  AAtoms:= if Result then Reader.Atoms else nil;
end;

{ The bare lower-case name of the type. }
function TypeWord(const AType: string): string;
begin
  Result:= LowerCase(Trim(AType.Split(['='])[0]));
  if StartsStr('system.', Result) then Result:= Copy(Result, Length('system.') + 1, MaxInt);
end;

function IsPlainTextType(const AType: string): Boolean;
begin
  Result:= (AType <> '') and MatchStr(TypeWord(AType), TEXT_TYPES);
end;

function IsPlainValueType(const AType: string): Boolean;
begin
  Result:= (AType <> '') and (MatchStr(TypeWord(AType), TEXT_TYPES) or MatchStr(TypeWord(AType), VALUE_TYPES));
end;

function ReturnTypeOf(const ASignature: string): string;
begin
  var Colon: Integer:= ASignature.IndexOf(':', ASignature.LastIndexOf(')') + 1);
  Result:= if Colon < 0 then '' else Trim(ASignature.Substring(Colon + 1).Split([';'])[0]);
end;

function AppendChainRoot(const AReceiver: string): string;
begin
  Result:= Trim(AReceiver);
  var RxLink: TRegEx:= TRegEx.Create('\s*\.\s*Append(Line|Format)?\s*$', [roIgnoreCase]);
  while True do
  begin
    var Plain: string:= MaskLinePreservingColumns(Result);
    var At: Integer:= Length(Plain);
    if EndsStr(')', Plain) then
    begin
      var Depth: Integer:= 0;
      while At > 0 do
      begin
        if Plain[At] = ')' then Inc(Depth) else if Plain[At] = '(' then Dec(Depth);
        if Depth = 0 then Break;
        Dec(At);
      end;
      Dec(At);
    end;
    var M: TMatch:= RxLink.Match(Copy(Plain, 1, At));
    if not M.Success then Exit;
    Result:= Trim(Copy(Result, 1, M.Index - 1));
  end;
end;

function IsOwnBuilder(const ALines: TArray<string>; AImplStart, AImplEnd: Integer; const AName: string): Boolean;
const
  CClass = '(?:System\s*\.\s*SysUtils\s*\.\s*)?TStringBuilder\s*';
  { the assignment with its argument list, up to the end of the statement: `TStringBuilder.Create(8) as TOther` is refused }
  CMade  = '^\s*(?::\s*' + CClass + ')?:=\s*(?:nil|' + CClass + '\.\s*Create\s*(\((?:[^()]++|(?1))*\))?)\s*(?:;|end\b|else\b)';
  CNil   = '^[^=]*=\s*nil\b';
  CUsed  = '^\s*(?:(?:,\s*\w+\s*)*:\s*' + CClass + ';|\.\s*\w)';
  CFreed = '\bFreeAndNil\s*\(\s*$';
  { how much text around the name is read: a longer argument list is refused }
  CAfter  = 1000;
  CBefore = 60;
begin
  Result:= False;
  if (AImplStart < 1) or (AImplEnd > Length(ALines)) then Exit;
  var Code: string;
  var InBrace: Boolean:= False;
  var InParen: Boolean:= False;
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= AImplStart to AImplEnd do Text.Append(MaskLineKeepingColumns(ALines[I - 1], InBrace, InParen)).Append(' ');
    Code:= Text.ToString;
  finally
    Text.Free;
  end;
  var RxMade : TRegEx:= TRegEx.Create(CMade, [roIgnoreCase]);
  var RxNil  : TRegEx:= TRegEx.Create(CNil, [roIgnoreCase]);
  var RxUsed : TRegEx:= TRegEx.Create(CUsed, [roIgnoreCase]);
  var RxFreed: TRegEx:= TRegEx.Create(CFreed, [roIgnoreCase]);
  for var M: TMatch in TRegEx.Matches(Code, '(?<![\w.&])' + TRegEx.Escape(AName) + '\b', [roIgnoreCase]) do
  begin
    var After: string:= Copy(Code, M.Index + M.Length, CAfter);
    var From: Integer:= Max(1, M.Index - CBefore);
    var Before: string:= Copy(Code, From, M.Index - From);
    if RxMade.IsMatch(After) then
      Result:= Result or not RxNil.IsMatch(After)
    else if not (RxUsed.IsMatch(After) and not EndsStr('@', TrimRight(Before)) or
       StartsStr(')', TrimLeft(After)) and RxFreed.IsMatch(Before)) then
      Exit(False);
  end;
end;

end.
