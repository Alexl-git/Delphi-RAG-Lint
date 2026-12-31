unit DRagLint.Report.RunOrder.Variants;

{ drag-lint 2.14 -- lane STARTEND314: `run-order`: the compiler links System.Variants without a word in a uses clause. Where it then
  stands was measured with dcc32 and dcc64 of Delphi 13 (tests: DLT.V314startend.Map): before a unit whose code needs a routine of
  System.Variants, and behind all other units when no unit does and one of them names the type. }

interface

uses
  DRagLint.Report.RunOrder.Code;

type
  /// <summary>What a source does with variants. vuNamed: it names the type and works with no value. vuWorks: its code assigns, converts,
  /// computes or clears one.</summary>
  TVariantUse = (vuNone, vuNamed, vuWorks);

/// <summary>What a source does with variants.</summary>
/// <param name="pCode">The scan of a unit or a program.</param>
/// <returns>The strongest use found.</returns>
/// <remarks>Read from the text: a variant that comes out of a routine or property of another unit is not seen when this source never names
/// the type.</remarks>
function VariantUseOf(const pCode: TRunCode): TVariantUse;

implementation

uses
  System.SysUtils, System.Generics.Collections;

type
  { V: Variant; P: PVariant; A: TArray<Variant> }
  TNameShape = (nsValue, nsPointer, nsArray);

  { A name that stands for a variant, and where: From..UpTo are token indexes. }
  TVariantName = record
    Name: string;
    From: Integer;
    UpTo: Integer;
    Shape: TNameShape;
  end;

  { Parameters of a routine that are variants: their places in its list, from 0. }
  TVariantTaker = record
    First: Integer;
    Last: Integer;
    IsArray: Boolean;
    IsOut: Boolean;
  end;

  { Judges one source. }
  TVariantScan = class
  strict private
    FCode: TRunCode;
    FNames: TList<TVariantName>;
    FTakers: TDictionary<string, TArray<TVariantTaker>>;
    FCount: Integer;
    FImplementation: Integer;
    FIsNamed: Boolean;
    FIsTouched: Boolean;
    function IsType(pAt: Integer): Boolean;
    function IsPointerType(pAt: Integer): Boolean;
    function IsHeading(pAt: Integer): Boolean;
    function InBrackets(pAt: Integer): Boolean;
    function RoutineEnd(pAt: Integer): Integer;
    function HasGlobal: Boolean;
    procedure NoteDeclaration(pAt: Integer);
    procedure NoteResult(pColon: Integer);
    function IsWorkedWith(pAt: Integer; pShape: TNameShape): Boolean;
    function Closing(pOpen: Integer): Integer;
    function IsVariantAsItIs(pFrom, pUpTo: Integer): Boolean;
    function ConvertsArgument(pAt: Integer; const pTakers: TArray<TVariantTaker>): Boolean;
    procedure NoteTaker(pAt: Integer);
    procedure NoteNames;
    function WorksAt(pAt: Integer): Boolean;
    function IsPassedOn(pBefore, pBehind: Integer): Boolean;
  public
    constructor Create(const pCode: TRunCode);
    destructor Destroy; override;
    function Run: TVariantUse;
  end;

constructor TVariantScan.Create(const pCode: TRunCode);
begin
  inherited Create;
  FCode:= pCode;
  FNames:= TList<TVariantName>.Create;
  FTakers:= TDictionary<string, TArray<TVariantTaker>>.Create;
  FCount:= pCode.WholeFile.UpTo;
  FImplementation:= 0;
  if pCode.IsProgram then Exit;
  while (FImplementation < FCount) and not pCode.IsWord(FImplementation, 'implementation') do Inc(FImplementation);
end;

destructor TVariantScan.Destroy;
begin
  FTakers.Free;
  FNames.Free;
  inherited Destroy;
end;

function TVariantScan.IsType(pAt: Integer): Boolean;
begin
  Result:= FCode.IsWord(pAt, 'Variant') or FCode.IsWord(pAt, 'OleVariant');
end;

function TVariantScan.IsPointerType(pAt: Integer): Boolean;
begin
  Result:= FCode.IsWord(pAt, 'PVariant') or FCode.IsWord(pAt, 'POleVariant');
end;

{ The end of the routine a token stands in, its heading and its local routines included. }
function TVariantScan.RoutineEnd(pAt: Integer): Integer;
begin
  if pAt >= FImplementation then
    for var Routine: TCodeRoutine in FCode.Routines do
      if Routine.Body.UpTo > pAt then Exit(Routine.Body.UpTo);
  Result:= FCount;
end;

{ "function X", "function TC.X": the name of a heading. }
function TVariantScan.IsHeading(pAt: Integer): Boolean;
begin
  while FCode.IsWord(pAt - 1, '.') do Dec(pAt, 2);
  Result:= FCode.IsWord(pAt - 1, 'function') or FCode.IsWord(pAt - 1, 'procedure') or FCode.IsWord(pAt - 1, 'property');
end;

{ True for a parameter: an open bracket stands before it in the same heading. }
function TVariantScan.InBrackets(pAt: Integer): Boolean;
begin
  var Depth: Integer:= 0;
  while pAt > 0 do
  begin
    Dec(pAt);
    if FCode.IsWord(pAt, ')') then Inc(Depth);
    if FCode.IsWord(pAt, '(') then Dec(Depth);
    if Depth < 0 then Exit(True);
    if FCode.IsWord(pAt, 'begin') or FCode.IsWord(pAt, 'end') or FCode.IsWord(pAt, 'implementation') or IsHeading(pAt) then Exit(False);
  end;
  Result:= False;
end;

{ A function that returns a variant: its name, and Result inside it. }
procedure TVariantScan.NoteResult(pColon: Integer);
var
  One: TVariantName;
begin
  var At: Integer:= pColon - 1;
  if FCode.IsWord(At, ')') or FCode.IsWord(At, ']') then
    while (At > 0) and not (FCode.IsWord(At, '(') or FCode.IsWord(At, '[')) do Dec(At);
  if FCode.IsWord(At, '(') or FCode.IsWord(At, '[') then Dec(At);
  if not IsHeading(At) then Exit;
  One.Shape:= nsValue;
  One.From:= FImplementation;
  One.UpTo:= FCount;
  One.Name:= FCode.Word(At);
  FNames.Add(One);
  if pColon < FImplementation then Exit;
  One.Name:= 'Result';
  One.From:= pColon;
  One.UpTo:= RoutineEnd(pColon);
  FNames.Add(One);
end;

{ pAt stands on the type. Takes the names in front of the colon. }
procedure TVariantScan.NoteDeclaration(pAt: Integer);
var
  One: TVariantName;
begin
  One.Shape:= if IsPointerType(pAt) then nsPointer else nsValue;
  if FCode.IsWord(pAt - 1, '<') or FCode.IsWord(pAt - 1, 'of') then
  begin
    if One.Shape = nsPointer then Exit;
    One.Shape:= nsArray;
    var Start: Integer:= pAt - 2;
    if FCode.IsWord(pAt - 1, 'of') then
      while (Start > 0) and not FCode.IsWord(Start, 'array') do Dec(Start);
    pAt:= Start;
  end;
  while FCode.IsWord(pAt - 1, '.') do Dec(pAt, 2);
  var Colon: Integer:= pAt - 1;
  if not FCode.IsWord(Colon, ':') then Exit;
  if FCode.IsWord(Colon - 1, ')') or FCode.IsWord(Colon - 1, ']') or IsHeading(Colon - 1) then
  begin
    if One.Shape = nsValue then NoteResult(Colon);
    Exit;
  end;
  { a field is known in the whole unit, a parameter and a local variable in their routine }
  var IsLocal: Boolean:= (Colon > FImplementation) and ((RoutineEnd(Colon) < FCount) or InBrackets(Colon));
  if (Colon < FImplementation) and InBrackets(Colon) then Exit;
  One.From:= if IsLocal then Colon else FImplementation;
  One.UpTo:= if IsLocal then RoutineEnd(Colon) else FCount;
  var At: Integer:= Colon - 1;
  repeat
    One.Name:= FCode.Word(At);
    FNames.Add(One);
    Dec(At, 2);
  until not FCode.IsWord(At + 1, ',');
end;

{ A variable of the unit itself is cleared at the end of the program. }
function TVariantScan.HasGlobal: Boolean;
begin
  for var Variable: TCodeVariable in FCode.Variables do
  begin
    var First: string:= Variable.TypeText.Split([' '])[0];
    if SameText(First, 'Variant') or SameText(First, 'OleVariant') then Exit(True);
  end;
  Result:= False;
end;

{ An argument as it is: nothing is converted. }
function TVariantScan.IsPassedOn(pBefore, pBehind: Integer): Boolean;
begin
  var Opens: Boolean:= FCode.IsWord(pBefore, '(') or FCode.IsWord(pBefore, ',') or FCode.IsWord(pBefore, '[');
  Result:= Opens and (FCode.IsWord(pBehind, ')') or FCode.IsWord(pBehind, ',') or FCode.IsWord(pBehind, ']'));
end;

{ pAt stands on a name of a variant, or on a pointer to one. }
function TVariantScan.IsWorkedWith(pAt: Integer; pShape: TNameShape): Boolean;
begin
  if FCode.IsWord(pAt + 1, ':') or IsHeading(pAt) then Exit(False);
  var Behind: Integer:= pAt + 1;
  if pShape <> nsValue then
  begin
    if not FCode.IsWord(Behind, if pShape = nsPointer then '^' else '[') then Exit(False);
    Behind:= Closing(Behind) + 1;
  end;
  var Before: Integer:= pAt - 1;
  while FCode.IsWord(Before, '.') do Dec(Before, 2);
  if FCode.IsWord(Before, 'read') or FCode.IsWord(Before, 'write') then Exit(False); { of a property }
  if FCode.IsWord(Before, '@') then Exit(False);
  { "V, W: Variant": the list of a declaration }
  if FCode.IsWord(Behind, ',') and not FCode.IsWord(Before, '(') and not FCode.IsWord(Before, ',') then Exit(False);
  Result:= not IsPassedOn(Before, Behind);
end;

{ The bracket that closes the one at pOpen. }
function TVariantScan.Closing(pOpen: Integer): Integer;
begin
  Result:= pOpen;
  var Depth: Integer:= 0;
  while Result < FCount do
  begin
    if FCode.IsWord(Result, '(') or FCode.IsWord(Result, '[') then Inc(Depth);
    if FCode.IsWord(Result, ')') or FCode.IsWord(Result, ']') then Dec(Depth);
    if Depth = 0 then Exit;
    Inc(Result);
  end;
end;

{ pAt stands on the type of a parameter. Notes the places of these parameters in the list of the routine. }
procedure TVariantScan.NoteTaker(pAt: Integer);
var
  One: TVariantTaker;
begin
  while FCode.IsWord(pAt - 1, '.') do Dec(pAt, 2);
  One.IsArray:= FCode.IsWord(pAt - 1, 'of');
  if not One.IsArray and not FCode.IsWord(pAt - 1, ':') then Exit;
  One.IsOut:= False;
  One.First:= 0;
  One.Last:= 0;
  var At: Integer:= pAt;
  while (At > 0) and not IsHeading(At) do
  begin
    Dec(At);
    if FCode.IsWord(At, 'out') and (One.First = 0) then One.IsOut:= True;
    if FCode.IsWord(At, ',') then Inc(One.Last);
    if not FCode.IsWord(At, ';') then Continue;
    Inc(One.Last);
    Inc(One.First);
    { the names in front of this semicolon belong to other types }
    while not (FCode.IsWord(At - 1, '(') or FCode.IsWord(At - 1, ';')) and (At > 0) do
    begin
      Dec(At);
      if not FCode.IsWord(At, ',') then Continue;
      Inc(One.Last);
      Inc(One.First);
    end;
  end;
  if FCode.IsWord(At, '(') then Exit; { a type: no name }
  var Name: string:= LowerCase(FCode.Word(At));
  var Known: TArray<TVariantTaker>;
  if not FTakers.TryGetValue(Name, Known) then Known:= nil;
  FTakers.AddOrSetValue(Name, Known + [One]);
end;

{ The tokens pFrom..pUpTo-1 are a variant as it is: V, Rec.V, P^, PVariant(X)^. }
function TVariantScan.IsVariantAsItIs(pFrom, pUpTo: Integer): Boolean;
begin
  Result:= False;
  var Last: Integer:= pUpTo - 1;
  var IsPointer: Boolean:= FCode.IsWord(Last, '^');
  if IsPointer then Dec(Last);
  if IsPointer and IsPointerType(pFrom) and FCode.IsWord(pFrom + 1, '(') and (Closing(pFrom + 1) = Last) then Exit(True);
  var Shape: TNameShape:= if IsPointer then nsPointer else nsValue;
  if FCode.IsWord(Last, ']') then
  begin
    Shape:= nsArray;
    while (Last > pFrom) and (Closing(Last) <> pUpTo - 1) do Dec(Last);
    Dec(Last);
  end;
  var First: Integer:= Last;
  while FCode.IsWord(First - 1, '.') do Dec(First, 2);
  if First <> pFrom then Exit;
  for var One: TVariantName in FNames do
    if (One.Shape = Shape) and FCode.IsWord(Last, One.Name) then Exit(True);
end;

{ pAt stands on the name of a call with a variant among its parameters. True when an argument for one of them is no variant yet, or
  is cleared because the parameter is an out one. }
function TVariantScan.ConvertsArgument(pAt: Integer; const pTakers: TArray<TVariantTaker>): Boolean;
begin
  Result:= False;
  if not FCode.IsWord(pAt + 1, '(') or FCode.IsWord(pAt + 2, ')') or IsHeading(pAt) then Exit;
  var Close: Integer:= Closing(pAt + 1);
  var Place: Integer:= 0;
  var From: Integer:= pAt + 2;
  while From < Close do
  begin
    var UpTo: Integer:= From;
    while (UpTo < Close) and not FCode.IsWord(UpTo, ',') do UpTo:= Closing(UpTo) + 1;
    for var Taker: TVariantTaker in pTakers do
    begin
      if (Place < Taker.First) or (Place > Taker.Last) then Continue;
      if Taker.IsOut then Exit(True); { cleared before the call }
      if Taker.IsArray and FCode.IsWord(From, '[') then Exit(True);
      if not Taker.IsArray and not IsVariantAsItIs(From, UpTo) then Exit(True);
    end;
    Inc(Place);
    From:= UpTo + 1;
  end;
end;

{ Reads the declarations of the whole source. }
procedure TVariantScan.NoteNames;
begin
  for var I: Integer:= 0 to FCount - 1 do
  begin
    var IsValue: Boolean:= IsType(I);
    if not IsValue and not IsPointerType(I) then Continue;
    FIsNamed:= FIsNamed or IsValue;
    FIsTouched:= True;
    NoteDeclaration(I);
    if IsValue and InBrackets(I) then NoteTaker(I);
  end;
end;

{ One token of the code: does it work with a variant? }
function TVariantScan.WorksAt(pAt: Integer): Boolean;
begin
  if IsType(pAt) and FCode.IsWord(pAt + 1, '(') then Exit(True);
  if IsPointerType(pAt) and FCode.IsWord(pAt + 1, '(') then
  begin
    var Close: Integer:= Closing(pAt + 1);
    if FCode.IsWord(Close + 1, '^') and not IsPassedOn(pAt - 1, Close + 2) then Exit(True);
  end;
  var Takers: TArray<TVariantTaker>;
  if FTakers.TryGetValue(LowerCase(FCode.Word(pAt)), Takers) and ConvertsArgument(pAt, Takers) then Exit(True);
  for var One: TVariantName in FNames do
    if (pAt >= One.From) and (pAt < One.UpTo) and FCode.IsWord(pAt, One.Name) and IsWorkedWith(pAt, One.Shape) then Exit(True);
  Result:= False;
end;

function TVariantScan.Run: TVariantUse;
begin
  NoteNames;
  if not FIsTouched then Exit(vuNone);
  if HasGlobal then Exit(vuWorks);
  for var I: Integer:= FImplementation to FCount - 1 do
    if WorksAt(I) then Exit(vuWorks);
  Result:= if FIsNamed then vuNamed else vuNone;
end;
function VariantUseOf(const pCode: TRunCode): TVariantUse;
begin
  var Scan: TVariantScan:= TVariantScan.Create(pCode);
  try
    Result:= Scan.Run;
  finally
    Scan.Free;
  end;
end;

end.
