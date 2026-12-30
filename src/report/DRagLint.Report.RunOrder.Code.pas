unit DRagLint.Report.RunOrder.Code;

{ drag-lint 2.14 -- lane STARTEND314: what run-order reads out of one source file: the uses clauses, the sections that run at
  program start and end, the class constructors and destructors, the routines with their bodies, the unit variables, and the
  actions (calls, frees, assignments) of a stretch of code. A scan of the preprocessed text, not a parse: it needs no index, so
  it can answer for any platform, configuration and define, and for library units. }

interface

uses
  System.SysUtils, System.Generics.Collections;

type
  /// <summary>The kinds of token the scan tells apart.</summary>
  TCodeTokenKind = (ctName, ctNumber, ctString, ctSymbol);

  /// <summary>One token: a slice of the text.</summary>
  TCodeToken = record
    Start: Integer;
    Size: Word;
    Kind: TCodeTokenKind;
    Line: Integer;
  end;

  /// <summary>One entry of a uses clause.</summary>
  TUsedUnit = record
    /// <summary>The name as written.</summary>
    Name: string;
    /// <summary>The file of "in", or ''.</summary>
    InFile: string;
    /// <summary>Line of the name, 1-based.</summary>
    Line: Integer;
  end;

  /// <summary>A stretch of tokens: From is the first, UpTo the one behind the last.</summary>
  TCodeRange = record
    From: Integer;
    UpTo: Integer;
    /// <summary>The line it starts at; 0 = there is no such stretch.</summary>
    Line: Integer;
    /// <returns>True when the file has it.</returns>
    function Exists: Boolean;
  end;

  /// <summary>One routine with a body.</summary>
  TCodeRoutine = record
    /// <summary>The name as written in the heading, generic parameters left out: Work or TFoo.Bar.</summary>
    Name: string;
    IsClassInit: Boolean;
    IsClassFinal: Boolean;
    Body: TCodeRange;
  end;

  /// <summary>One variable of the unit.</summary>
  TCodeVariable = record
    Name: string;
    /// <summary>The first words of its type.</summary>
    TypeText: string;
    Line: Integer;
  end;

  /// <summary>What a statement does, as far as the scan can tell.</summary>
  TCodeActionKind = (caCall, caFree, caClear, caAssign);

  /// <summary>One thing a stretch of code does.</summary>
  TCodeAction = record
    Kind: TCodeActionKind;
    /// <summary>The routine called, or the variable freed, set to nil or assigned.</summary>
    Target: string;
    /// <summary>The first argument of a call or the start of the assigned value, blanks removed; may be cut.</summary>
    Value: string;
    Line: Integer;
  end;

  /// <summary>One source file as run-order needs it.</summary>
  /// <remarks>Immutable after Create. Not thread-safe while it is created.</remarks>
  TRunCode = class
  strict private
    FText: string;
    FTokens: TArray<TCodeToken>;
    FUsedUnits: TList<TUsedUnit>;
    FRoutines: TList<TCodeRoutine>;
    FByName: TDictionary<string, Integer>; { lower-case heading -> index in FRoutines }
    FVariables: TList<TCodeVariable>;
    FThreadClasses: TList<string>;
    FInit: TCodeRange;
    FFinal: TCodeRange;
    FMain: TCodeRange;
    FIsProgram: Boolean;
    procedure Tokenize;
    procedure Scan;
    function ReadUses(pAt: Integer): Integer;
    function ReadVariables(pAt: Integer): Integer;
    function ReadRoutine(pAt: Integer; pHasBody, pOfClass: Boolean): Integer;
    function SkipTypeBody(pAt: Integer): Integer;
    function BodyEnd(pAt: Integer; out pBegin: Integer): Integer;
    function StartsType(pAt: Integer): Boolean;
    function FinalEnd: Integer;
  public
    /// <summary>Reads one file's text.</summary>
    /// <param name="pText">The text after the directives were applied: inactive branches are blanks, lines are kept.</param>
    constructor Create(const pText: string);
    destructor Destroy; override;
    /// <param name="pAt">Index of the token; outside the file gives ''.</param>
    /// <returns>The token as written.</returns>
    function Word(pAt: Integer): string;
    /// <param name="pAt">Index of the token; outside the file gives False.</param>
    /// <param name="pWord">The word, any case.</param>
    /// <returns>True when that token is this word or symbol.</returns>
    function IsWord(pAt: Integer; const pWord: string): Boolean;
    /// <param name="pAt">Index of a token in the file.</param>
    /// <returns>Its line, 1-based.</returns>
    function LineAt(pAt: Integer): Integer;
    /// <summary>What a stretch of code does, in source order.</summary>
    /// <param name="pRange">The stretch; one that does not exist gives nil.</param>
    /// <returns>Calls, frees and assignments. Conditions are not weighed: an action behind an IF is listed too.</returns>
    function Actions(const pRange: TCodeRange): TArray<TCodeAction>;
    /// <summary>Finds a routine by the name of its heading, any case.</summary>
    /// <returns>False when this file has no body for it.</returns>
    function FindRoutine(const pName: string; out pRoutine: TCodeRoutine): Boolean;
    /// <summary>True when a name occurs in the stretch as the start of a name chain.</summary>
    /// <param name="pRange">The stretch.</param>
    /// <param name="pName">The name, any case.</param>
    /// <param name="pLine">The first line it stands at.</param>
    /// <returns>True when it does.</returns>
    function Mentions(const pRange: TCodeRange; const pName: string; out pLine: Integer): Boolean;
    /// <summary>The uses clauses: interface first, then implementation, in source order.</summary>
    property UsedUnits: TList<TUsedUnit> read FUsedUnits;
    property Routines: TList<TCodeRoutine> read FRoutines;
    property Variables: TList<TCodeVariable> read FVariables;
    /// <summary>The classes of this file that are declared as class(TThread).</summary>
    property ThreadClasses: TList<string> read FThreadClasses;
    /// <summary>The text the scan was made from: inactive branches are blanks, lines are those of the file.</summary>
    property Text: string read FText;
    /// <summary>The initialization section, or the begin block of a unit.</summary>
    property Init: TCodeRange read FInit;
    property Final: TCodeRange read FFinal;
    /// <summary>The main block of a program.</summary>
    property Main: TCodeRange read FMain;
    property IsProgram: Boolean read FIsProgram;
    /// <summary>Where a name stands, as the first word of a name chain or behind a dot.</summary>
    /// <param name="pName">The name, any case.</param>
    /// <returns>Token indexes in source order.</returns>
    function Places(const pName: string): TArray<Integer>;
    /// <summary>The routine whose body holds a token.</summary>
    /// <param name="pAt">Index of the token.</param>
    /// <returns>Its name, or '' when the token is in no routine.</returns>
    function RoutineAt(pAt: Integer): string;
    /// <summary>True when the implementation section names Variant or OleVariant: the compiler then makes the unit use System.Variants
    /// behind its own uses clauses, without a word in the source.</summary>
    /// <returns>True also for some units where the compiler had no need to.</returns>
    function HandlesVariants: Boolean;
    /// <summary>All tokens of the file as one stretch.</summary>
    /// <returns>From 0 to the last token.</returns>
    function WholeFile: TCodeRange;
  end;

implementation

uses
  DRagLint.Core.Encoding;

const
  VALUE_WORDS = 12;
  TYPE_WORDS_KEPT = 3; { of a variable's type, enough for "TList<TFoo" }
  BEFORE_ROUTINE: array [0..5] of string = (';', 'class', 'end', ']', 'implementation', 'interface');
  ROUTINE_WORDS: array [0..4] of string = ('procedure', 'function', 'constructor', 'destructor', 'operator');
  BLOCK_WORDS: array [0..3] of string = ('begin', 'case', 'try', 'asm');
  TYPE_WORDS: array [0..4] of string = ('class', 'record', 'object', 'interface', 'dispinterface');
  SECTION_WORDS: array [0..18] of string = ('type', 'const', 'var', 'threadvar', 'resourcestring', 'label', 'procedure', 'function',
    'constructor', 'destructor', 'operator', 'class', 'implementation', 'initialization', 'finalization', 'begin', 'uses', 'exports', 'end');
  NO_CALL_WORDS: array [0..34] of string = ('if', 'while', 'until', 'for', 'case', 'of', 'and', 'or', 'not', 'xor', 'div', 'mod', 'in', 'is',
    'as', 'shl', 'shr', 'then', 'else', 'do', 'to', 'downto', 'with', 'begin', 'end', 'try', 'except', 'finally', 'repeat', 'raise', 'on',
    'inherited', 'array', 'procedure', 'function');
  { built in or a cast: no step of its own }
  QUIET_CALLS: array [0..27] of string = ('assigned', 'length', 'sizeof', 'high', 'low', 'ord', 'chr', 'inc', 'dec', 'pointer', 'integer',
    'cardinal', 'string', 'pchar', 'pansichar', 'ansistring', 'byte', 'word', 'tobject', 'nativeint', 'nativeuint', 'typeinfo', 'include',
    'exclude', 'boolean', 'char', 'setlength', 'exit');
  FREE_METHODS: array [0..2] of string = ('free', 'destroy', 'disposeof');
  FREE_ROUTINES: array [0..3] of string = ('freeandnil', 'dispose', 'freemem', 'closehandle');

function IsOneOf(const pWord: string; const pWords: array of string): Boolean;
begin
  for var W: string in pWords do
    if SameText(W, pWord) then Exit(True);
  Result:= False;
end;

{ TCodeRange }

function TCodeRange.Exists: Boolean;
begin
  Result:= Line > 0;
end;

{ TRunCode }

constructor TRunCode.Create(const pText: string);
begin
  inherited Create;
  FText:= pText;
  FUsedUnits:= TList<TUsedUnit>.Create;
  FRoutines:= TList<TCodeRoutine>.Create;
  FByName:= TDictionary<string, Integer>.Create;
  FVariables:= TList<TCodeVariable>.Create;
  FThreadClasses:= TList<string>.Create;
  Tokenize;
  Scan;
end;

destructor TRunCode.Destroy;
begin
  FThreadClasses.Free;
  FVariables.Free;
  FByName.Free;
  FRoutines.Free;
  FUsedUnits.Free;
  inherited Destroy;
end;

procedure TRunCode.Tokenize;
const
  FIRST_ROOM = 256;
  LONG_QUOTE = 3;
var
  P, Start, Line, StartLine, Count: Integer;
  C: Char;

  procedure Add(pKind: TCodeTokenKind; pStart, pSize, pLine: Integer);
  begin
    if Count = Length(FTokens) then SetLength(FTokens, Count * 2 + FIRST_ROOM);
    FTokens[Count].Start:= pStart;
    FTokens[Count].Size:= System.Word(if pSize > High(System.Word) then High(System.Word) else pSize);
    FTokens[Count].Kind:= pKind;
    FTokens[Count].Line:= pLine;
    Inc(Count);
  end;

  function At(pIndex: Integer): Char;
  begin
    Result:= if pIndex <= Length(FText) then FText[pIndex] else #0;
  end;

  procedure SkipTo(const pEnd: string);
  begin
    while P <= Length(FText) do
    begin
      if (FText[P] = pEnd[1]) and ((Length(pEnd) = 1) or (At(P + 1) = pEnd[2])) then
      begin
        Inc(P, Length(pEnd));
        Exit;
      end;
      if FText[P] = #10 then Inc(Line);
      Inc(P);
    end;
  end;

  { From the first quote behind the string. 'it''s' is one string; a multi-line string ends at the next run of quotes. }
  procedure SkipString;
  var
    Quotes: Integer;
  begin
    Quotes:= 0;
    while At(P) = '''' do
    begin
      Inc(P);
      Inc(Quotes);
    end;
    if not Odd(Quotes) then Exit;
    if (Quotes >= LONG_QUOTE) and CharInSet(At(P), [#13, #10]) then
    begin
      SkipTo(StringOfChar('''', 2));
      while At(P) = '''' do Inc(P);
      Exit;
    end;
    while (P <= Length(FText)) and (FText[P] <> #10) do
    begin
      Inc(P);
      if FText[P - 1] <> '''' then Continue;
      if At(P) <> '''' then Break;
      Inc(P);
    end;
  end;

begin
  P:= 1;
  Line:= 1;
  Count:= 0;
  while P <= Length(FText) do
  begin
    C:= FText[P];
    if C = #10 then Inc(Line);
    if C <= ' ' then
    begin
      Inc(P);
      Continue;
    end;
    Start:= P;
    StartLine:= Line;
    if C = '{' then
      SkipTo('}')
    else if (C = '(') and (At(P + 1) = '*') then
    begin
      Inc(P, 2);
      SkipTo('*)');
    end
    else if (C = '/') and (At(P + 1) = '/') then
      while (P <= Length(FText)) and (FText[P] <> #10) do Inc(P)
    else if C = '''' then
    begin
      SkipString;
      Add(ctString, Start, P - Start, StartLine);
    end
    else if (C = '&') or IsNameStart(C) then
    begin
      while IsNameChar(At(P)) or (P = Start) do Inc(P);
      if C = '&' then Inc(Start);
      Add(ctName, Start, P - Start, StartLine);
    end
    else if CharInSet(C, ['0'..'9', '$', '#', '%']) then
    begin
      Inc(P);
      while IsNameChar(At(P)) or ((At(P) = '.') and CharInSet(At(P + 1), ['0'..'9'])) do Inc(P);
      Add(ctNumber, Start, P - Start, StartLine);
    end
    else
    begin
      Inc(P, if (C = ':') and (At(P + 1) = '=') then 2 else 1);
      Add(ctSymbol, Start, P - Start, StartLine);
    end;
  end;
  SetLength(FTokens, Count);
end;

function TRunCode.Word(pAt: Integer): string;
begin
  Result:= '';
  if (pAt >= 0) and (pAt < Length(FTokens)) then Result:= Copy(FText, FTokens[pAt].Start, FTokens[pAt].Size);
end;

function TRunCode.IsWord(pAt: Integer; const pWord: string): Boolean;
begin
  if (pAt < 0) or (pAt >= Length(FTokens)) or (FTokens[pAt].Size <> Length(pWord)) then Exit(False);
  if FTokens[pAt].Kind in [ctString, ctNumber] then Exit(False);
  var Start: Integer:= FTokens[pAt].Start;
  for var I: Integer:= 1 to Length(pWord) do
    if UpCase(FText[Start + I - 1]) <> UpCase(pWord[I]) then Exit(False);
  Result:= True;
end;

function TRunCode.LineAt(pAt: Integer): Integer;
begin
  Result:= if (pAt >= 0) and (pAt < Length(FTokens)) then FTokens[pAt].Line else 0;
end;

function TRunCode.WholeFile: TCodeRange;
begin
  Result.From:= 0;
  Result.UpTo:= Length(FTokens);
  Result.Line:= 1;
end;

{ The token of the "end" that closes the file ("end."), or the number of tokens. }
function TRunCode.FinalEnd: Integer;
begin
  for var I: Integer:= Length(FTokens) - 1 downto 1 do
    if IsWord(I, '.') and IsWord(I - 1, 'end') then Exit(I - 1);
  Result:= Length(FTokens);
end;

function TRunCode.ReadUses(pAt: Integer): Integer;
var
  Used: TUsedUnit;
begin
  Result:= pAt + 1;
  while (Result < Length(FTokens)) and not IsWord(Result, ';') do
  begin
    Used:= Default(TUsedUnit);
    Used.Line:= LineAt(Result);
    while (Result < Length(FTokens)) and not (IsWord(Result, ',') or IsWord(Result, ';') or IsWord(Result, 'in')) do
    begin
      Used.Name:= Used.Name + Word(Result);
      Inc(Result);
    end;
    if IsWord(Result, 'in') then
    begin
      Used.InFile:= Word(Result + 1).DeQuotedString('''');
      while (Result < Length(FTokens)) and not (IsWord(Result, ',') or IsWord(Result, ';')) do Inc(Result);
    end;
    if Used.Name <> '' then FUsedUnits.Add(Used);
    if IsWord(Result, ',') then Inc(Result);
  end;
  Inc(Result);
end;

{ pAt stands on class, record, object, interface or dispinterface: does a type body with an "end" follow? }
function TRunCode.StartsType(pAt: Integer): Boolean;
var
  Next: Integer;
begin
  { "T: record" in a generic heading is a constraint }
  if IsWord(pAt, 'record') then Exit(not IsWord(pAt + 1, '>') and not IsWord(pAt + 1, ',') and not IsWord(pAt + 1, ';'));
  if not (IsWord(pAt - 1, '=') or IsWord(pAt - 1, 'packed')) or not IsOneOf(Word(pAt), TYPE_WORDS) then Exit(False);
  Next:= pAt + 1;
  if IsWord(Next, 'of') then Exit(False);
  while IsWord(Next, 'sealed') or IsWord(Next, 'abstract') do Inc(Next);
  if IsWord(Next, '(') then
  begin
    while (Next < Length(FTokens)) and not IsWord(Next, ')') do Inc(Next);
    Inc(Next);
  end;
  Result:= not IsWord(Next, ';');
end;

function TRunCode.SkipTypeBody(pAt: Integer): Integer;
var
  Depth: Integer;
begin
  Depth:= 0;
  Result:= pAt;
  while Result < Length(FTokens) do
  begin
    if IsWord(Result, 'implementation') then Exit; { never inside a type: the scan had lost its place }
    if StartsType(Result) then Inc(Depth);
    if IsWord(Result, 'end') then
    begin
      Dec(Depth);
      if Depth <= 0 then Exit(Result + 1);
    end;
    Inc(Result);
  end;
end;

{ From behind a heading to behind the "end" of its block. pBegin = the first token inside. Local routines are skipped. }
function TRunCode.BodyEnd(pAt: Integer; out pBegin: Integer): Integer;
var
  Depth, Nested: Integer;
begin
  Depth:= 0;
  Nested:= 0;
  pBegin:= pAt;
  Result:= pAt;
  while Result < Length(FTokens) do
  begin
    if (Depth = 0) and StartsType(Result) then
    begin
      Result:= SkipTypeBody(Result);
      Continue;
    end;
    if FTokens[Result].Kind = ctName then
    begin
      if (Depth = 0) and IsOneOf(Word(Result), ROUTINE_WORDS) and (IsWord(Result - 1, ';') or IsWord(Result - 1, 'end')) then
      begin
        Inc(Nested);
        while (Result < Length(FTokens)) and not IsWord(Result, ';') do Inc(Result);
        if IsWord(Result + 1, 'forward') then Dec(Nested);
      end
      else if IsOneOf(Word(Result), BLOCK_WORDS) then
      begin
        if (Depth = 0) and (Nested = 0) then pBegin:= Result + 1;
        Inc(Depth);
      end
      else if IsWord(Result, 'end') then
      begin
        Dec(Depth);
        if (Depth <= 0) and (Nested = 0) then Exit(Result + 1);
        if Depth <= 0 then
        begin
          Dec(Nested);
          Depth:= 0;
        end;
      end;
    end;
    Inc(Result);
  end;
end;

{ pAt stands on procedure, function, ... Returns the token behind the heading, or behind the body when it has one. }
function TRunCode.ReadRoutine(pAt: Integer; pHasBody, pOfClass: Boolean): Integer;
var
  Routine: TCodeRoutine;
  Parens, Angles: Integer;
begin
  Routine:= Default(TCodeRoutine);
  Routine.IsClassInit:= pOfClass and IsWord(pAt, 'constructor');
  Routine.IsClassFinal:= pOfClass and IsWord(pAt, 'destructor');
  Result:= pAt + 1;
  Angles:= 0;
  while (Result < Length(FTokens)) and ((Angles > 0) or (FTokens[Result].Kind = ctName) or IsWord(Result, '.') or IsWord(Result, '<')) do
  begin
    if IsWord(Result, '<') then Inc(Angles)
    else if IsWord(Result, '>') then Dec(Angles)
    else if Angles = 0 then Routine.Name:= Routine.Name + Word(Result);
    Inc(Result);
  end;
  Parens:= 0;
  while (Result < Length(FTokens)) and ((Parens > 0) or not IsWord(Result, ';')) do
  begin
    if IsWord(Result, '(') then Inc(Parens);
    if IsWord(Result, ')') then Dec(Parens);
    Inc(Result);
  end;
  Inc(Result);
  if not pHasBody then Exit;
  while (Result < Length(FTokens)) and (FTokens[Result].Kind = ctName) and not IsOneOf(Word(Result), SECTION_WORDS) and not IsWord(Result, 'asm') do
  begin
    if IsWord(Result, 'forward') or IsWord(Result, 'external') then pHasBody:= False;
    while (Result < Length(FTokens)) and not IsWord(Result, ';') do Inc(Result);
    Inc(Result);
  end;
  if not pHasBody then Exit;
  Routine.Body.UpTo:= BodyEnd(Result, Routine.Body.From);
  Routine.Body.Line:= LineAt(pAt);
  Result:= Routine.Body.UpTo;
  FByName.TryAdd(LowerCase(Routine.Name), FRoutines.Count);
  FRoutines.Add(Routine);
end;

function TRunCode.ReadVariables(pAt: Integer): Integer;
var
  Names: TArray<string>;
  Variable: TCodeVariable;
  Depth: Integer;
begin
  Result:= pAt + 1;
  while (Result < Length(FTokens)) and (IsWord(Result, '[') or ((FTokens[Result].Kind = ctName) and not IsOneOf(Word(Result), SECTION_WORDS))) do
  begin
    if IsWord(Result, '[') then
    begin
      while (Result < Length(FTokens)) and not IsWord(Result, ']') do Inc(Result);
      Inc(Result);
      Continue;
    end;
    Variable.Line:= LineAt(Result);
    Names:= nil;
    while (Result < Length(FTokens)) and not IsWord(Result, ':') and not IsWord(Result, ';') do
    begin
      if FTokens[Result].Kind = ctName then Names:= Names + [Word(Result)];
      Inc(Result);
    end;
    Variable.TypeText:= Trim(string.Join(' ', [Word(Result + 1), Word(Result + 2), Word(Result + TYPE_WORDS_KEPT)]));
    for var Name: string in Names do
    begin
      Variable.Name:= Name;
      FVariables.Add(Variable);
    end;
    Depth:= 0;
    while (Result < Length(FTokens)) and ((Depth > 0) or not IsWord(Result, ';')) do
    begin
      if StartsType(Result) then
      begin
        Result:= SkipTypeBody(Result);
        Continue;
      end;
      if IsWord(Result, '(') then Inc(Depth);
      if IsWord(Result, ')') then Dec(Depth);
      Inc(Result);
    end;
    Inc(Result);
  end;
end;

procedure TRunCode.Scan;
var
  I, Last: Integer;
  InBody: Boolean;

  procedure Range(var pRange: TCodeRange; pFrom: Integer);
  begin
    pRange.From:= pFrom + 1;
    pRange.UpTo:= pFrom + 1;
    while (pRange.UpTo < Last) and not IsWord(pRange.UpTo, 'finalization') do Inc(pRange.UpTo);
    pRange.Line:= LineAt(pFrom);
    I:= pRange.UpTo;
  end;

  { The parameters of a routine type, with a "var" of their own, and the values of a constant. }
  procedure SkipBrackets;
  begin
    var Depth: Integer:= 0;
    repeat
      if IsWord(I, '(') then Inc(Depth);
      if IsWord(I, ')') then Dec(Depth);
      Inc(I);
    until (Depth = 0) or (I >= Last);
  end;

begin
  FIsProgram:= not IsWord(0, 'unit');
  InBody:= FIsProgram;
  Last:= FinalEnd;
  I:= 0;
  while I < Last do
  begin
    if IsWord(I, 'uses') then
      I:= ReadUses(I)
    else if IsWord(I, 'implementation') then
    begin
      InBody:= True;
      Inc(I);
    end
    else if StartsType(I) then
    begin
      if IsWord(I, 'class') and IsWord(I + 1, '(') and IsWord(I + 2, 'TThread') then FThreadClasses.Add(Word(I - 2));
      I:= SkipTypeBody(I);
    end
    else if IsWord(I, '(') then
      SkipBrackets
    else if IsWord(I, 'var') or IsWord(I, 'threadvar') then
      I:= ReadVariables(I)
    else if (FTokens[I].Kind = ctName) and IsOneOf(Word(I), ROUTINE_WORDS) and IsOneOf(Word(I - 1), BEFORE_ROUTINE) then
      I:= ReadRoutine(I, InBody, IsWord(I - 1, 'class'))
    else if InBody and IsWord(I, 'initialization') then
      Range(FInit, I)
    else if InBody and IsWord(I, 'finalization') then
      Range(FFinal, I)
    else if InBody and IsWord(I, 'begin') then
    begin
      if FIsProgram then Range(FMain, I) else Range(FInit, I);
    end
    else
      Inc(I);
  end;
end;

function TRunCode.HandlesVariants: Boolean;
begin
  var Inside: Boolean:= FIsProgram;
  for var I: Integer:= 0 to Length(FTokens) - 1 do
    if not Inside then
      Inside:= IsWord(I, 'implementation')
    else if IsWord(I, 'Variant') or IsWord(I, 'OleVariant') then
      Exit(True);
  Result:= False;
end;

function TRunCode.Places(const pName: string): TArray<Integer>;
begin
  Result:= nil;
  for var I: Integer:= 0 to Length(FTokens) - 1 do
    if IsWord(I, pName) then Result:= Result + [I];
end;

function TRunCode.RoutineAt(pAt: Integer): string;
begin
  for var Routine: TCodeRoutine in FRoutines do
    if (pAt >= Routine.Body.From) and (pAt < Routine.Body.UpTo) then Exit(Routine.Name);
  Result:= '';
end;

function TRunCode.FindRoutine(const pName: string; out pRoutine: TCodeRoutine): Boolean;
begin
  var Index: Integer;
  Result:= FByName.TryGetValue(LowerCase(pName), Index);
  pRoutine:= if Result then FRoutines[Index] else Default(TCodeRoutine);
end;

function TRunCode.Mentions(const pRange: TCodeRange; const pName: string; out pLine: Integer): Boolean;
begin
  pLine:= 0;
  if not pRange.Exists then Exit(False);
  for var I: Integer:= pRange.From to pRange.UpTo - 1 do
    if IsWord(I, pName) and not IsWord(I - 1, '.') then
    begin
      pLine:= LineAt(I);
      Exit(True);
    end;
  Result:= False;
end;

function TRunCode.Actions(const pRange: TCodeRange): TArray<TCodeAction>;
var
  Found: TList<TCodeAction>;
  I, First: Integer;

  function Text(pFrom: Integer): string;
  var
    Depth, At: Integer;
  begin
    Result:= '';
    Depth:= 0;
    At:= pFrom;
    while (At < pRange.UpTo) and (At < pFrom + VALUE_WORDS) do
    begin
      if (Depth = 0) and (IsWord(At, ';') or IsWord(At, ',') or IsWord(At, ')')) then Break;
      if IsWord(At, '(') then Inc(Depth);
      if IsWord(At, ')') then Dec(Depth);
      Result:= Result + Word(At);  // dl:ok concat-in-loop@e859 -- REVIEWED 2026-12-30 STARTEND314: at most VALUE_WORDS short words
      Inc(At);
    end;
  end;

  procedure Add(pKind: TCodeActionKind; const pTarget, pValue: string);
  var
    Action: TCodeAction;
  begin
    Action.Kind:= pKind;
    Action.Target:= pTarget;
    Action.Value:= pValue;
    Action.Line:= LineAt(First);
    Found.Add(Action);
  end;

  function StartsStatement: Boolean;
  const
    BEFORE: array [0..11] of string = (';', 'begin', 'then', 'else', 'do', 'try', 'finally', 'except', 'repeat', 'initialization', 'finalization', ':');
  begin
    Result:= (First = pRange.From) or IsOneOf(Word(First - 1), BEFORE);
  end;

  function EndsStatement: Boolean;
  begin
    Result:= (I >= pRange.UpTo) or IsWord(I, ';') or IsWord(I, 'end') or IsWord(I, 'else');
  end;

  procedure ReadChain;
  var
    Name, Last: string;
  begin
    First:= I;
    Name:= Word(I);
    Last:= Name;
    while IsWord(I + 1, '.') and (I + 2 < pRange.UpTo) do
    begin
      Last:= Word(I + 2);
      Name:= Name + '.' + Last;  // dl:ok concat-in-loop@32a3 -- REVIEWED 2026-12-30 STARTEND314: the parts of one dotted name
      Inc(I, 2);
    end;
    Inc(I);
    if IsWord(I, ':=') and StartsStatement then
    begin
      if IsWord(I + 1, 'nil') then Add(caClear, Name, 'nil') else Add(caAssign, Name, Text(I + 1));
      Exit;
    end;
    if IsOneOf(Last, FREE_METHODS) and (Name <> Last) then
    begin
      Add(caFree, Name.Substring(0, Name.Length - Last.Length - 1), '');
      Exit;
    end;
    if not IsWord(I, '(') and not (StartsStatement and EndsStatement) then Exit;
    if IsOneOf(Name, QUIET_CALLS) then Exit;
    if IsOneOf(Name, FREE_ROUTINES) and IsWord(I, '(') then
      Add(caFree, Text(I + 1), Name)
    else
      Add(caCall, Name, if IsWord(I, '(') then Text(I + 1) else '');
  end;

begin
  if not pRange.Exists then Exit(nil);
  Found:= TList<TCodeAction>.Create;
  try
    I:= pRange.From;
    while I < pRange.UpTo do
      if (FTokens[I].Kind = ctName) and not IsOneOf(Word(I), NO_CALL_WORDS) and not IsWord(I - 1, '.') then
        ReadChain
      else
        Inc(I);
    Result:= Found.ToArray;
  finally
    Found.Free;
  end;
end;

end.
