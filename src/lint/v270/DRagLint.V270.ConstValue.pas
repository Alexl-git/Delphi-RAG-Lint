unit DRagLint.V270.ConstValue;

{ The value of a constant expression as the index can know it: literals, named constants and enum values of the project or
  the platform library, sets, and the operators a default value or a constant declaration uses. Two texts with the same
  value (False and 0, $FF and 255, a constant and its literal) give the same answer. }

interface

uses
  System.SysUtils
  , DRagLint.Core.Interfaces
  ;

type
  /// <summary>Evaluates constant expressions of one project.</summary>
  /// <remarks>Never guesses: a name with several declarations of different value, a cast to a type other than an enum, a
  /// function call and a text the index cut short have no value. Not thread-safe.</remarks>
  TConstReader = class  // dl:ok high-response@f0a5 -- REVIEWED 2026-12-24 NEWRULE27-A: one small parser; its parts call each other
  private
    FStore, FLib: ISymbolStore;
    FText  : string;
    FPos   : Integer;
    FFileId: Int64;
    FEnum  : string;
    FHops  : Integer;
    FFailed: Boolean;
    FOnMissing: TFunc<string, string>;
    function Take(const AToken: string): Boolean;
    function TakeWord(const AWord: string): Boolean;
    function Fail: string;
    function Sum: string;
    function Product: string;
    function Factor: string;
    function NumberValue: string;
    function StringValue: string;
    function SetValue: string;
    function NamedValue: string;
    function ValueOfName(const AName: string): string;
    function Combine(const AOp, ALeft, ARight: string): string;
  public
    /// <summary>Creates a reader over the two indexes.</summary>
    /// <param name="AStore">The project index.</param>
    /// <param name="ALibStore">The platform library index, or nil.</param>
    constructor Create(const AStore, ALibStore: ISymbolStore);
    /// <summary>The value of an expression.</summary>
    /// <param name="AExpr">The expression, comments removed.</param>
    /// <param name="AFileId">The file it stands in; a constant declared there wins over a homonym. 0: none.</param>
    /// <param name="AEnum">The bare name of the type it is assigned to; an enum value of that type wins. May be ''.</param>
    /// <param name="AValue">A text that is equal for equal values: 'i:255', 'f:1.5', 's:abc', 'set:i:1,i:2'.</param>
    /// <returns>False when the value is not known.</returns>
    function TryValue(const AExpr: string; AFileId: Int64; const AEnum: string; out AValue: string): Boolean;
    /// <summary>Asked for a name neither index declares in this spelling; '' = not known. nil: such a name has no value.</summary>
    property OnMissing: TFunc<string, string> read FOnMissing write FOnMissing;
  end;

implementation

uses
  DRagLint.Lint.InReach,
  System.Generics.Collections
  , DRagLint.Core.Model
  ;

const
  MAX_HOPS   = 8;      { const A = B; B = C; ..: a cycle ends here }
  INT_MARK   = 'i:';
  FLOAT_MARK = 'f:';
  TEXT_MARK  = 's:';
  SET_MARK   = 'set:';
  IDENT_START = ['A'..'Z', 'a'..'z', '_'];
  IDENT_PART  = ['A'..'Z', 'a'..'z', '_', '0'..'9'];
  DIGITS      = ['0'..'9'];
  HEX_DIGITS  = ['0'..'9', 'A'..'F', 'a'..'f'];
  BLANKS      = [' ', #9, #10, #13];

constructor TConstReader.Create(const AStore, ALibStore: ISymbolStore);
begin
  inherited Create;
  FStore:= AStore;
  FLib  := ALibStore;
end;

function TConstReader.TryValue(const AExpr: string; AFileId: Int64; const AEnum: string; out AValue: string): Boolean;
begin
  AValue:= '';
  if (Trim(AExpr) = '') or AExpr.Contains('...') or (FHops >= MAX_HOPS) then Exit(False);
  { a constant's own expression is read while the outer one is half done: keep the outer state }
  var OldText  : string := FText;
  var OldPos   : Integer:= FPos;
  var OldFile  : Int64  := FFileId;
  var OldEnum  : string := FEnum;
  var OldFailed: Boolean:= FFailed;
  Inc(FHops);
  try
    FText  := AExpr;
    FPos   := 1;
    FFileId:= AFileId;
    FEnum  := AEnum;
    FFailed:= False;
    AValue := Sum;
    Take('');
    Result:= not FFailed and (FPos > Length(FText));
  finally
    Dec(FHops);
    FText  := OldText;
    FPos   := OldPos;
    FFileId:= OldFile;
    FEnum  := OldEnum;
    FFailed:= OldFailed;
  end;
  if not Result then AValue:= '';
end;

{ Skips blanks, then takes AToken when it stands there. '' only skips. }
function TConstReader.Take(const AToken: string): Boolean;
begin
  while (FPos <= Length(FText)) and CharInSet(FText[FPos], BLANKS) do Inc(FPos);
  Result:= (AToken <> '') and (Copy(FText, FPos, Length(AToken)) = AToken);
  if Result then Inc(FPos, Length(AToken));
end;

function TConstReader.TakeWord(const AWord: string): Boolean;
begin
  Take('');
  var After: Integer:= FPos + Length(AWord);
  Result:= SameText(Copy(FText, FPos, Length(AWord)), AWord) and ((After > Length(FText)) or not CharInSet(FText[After], IDENT_PART));
  if Result then FPos:= After;
end;

function TConstReader.Fail: string;
begin
  FFailed:= True;
  Result := '';
end;

{ The integer behind an 'i:' value. }
function IntOf(const AValue: string; out ANumber: Int64): Boolean;
begin
  Result:= AValue.StartsWith(INT_MARK) and TryStrToInt64(AValue.Substring(Length(INT_MARK)), ANumber);
end;

function TConstReader.Combine(const AOp, ALeft, ARight: string): string;
var
  A, B: Int64;
begin
  if FFailed then Exit('');
  if (AOp = '+') and ALeft.StartsWith(TEXT_MARK) and ARight.StartsWith(TEXT_MARK) then
    Exit(ALeft + ARight.Substring(Length(TEXT_MARK)));
  if not (IntOf(ALeft, A) and IntOf(ARight, B)) then Exit(Fail);
  {$Q-,R-}   { an overflow wraps, as the compiler's Int64 constant does not: such a text is no default value }
  if AOp = '+' then A:= A + B  // dl:ok string-if-chain@6746 -- REVIEWED 2026-12-24 NEWRULE27-A: an operator table reads worse than the five operators
  else if AOp = '-' then A:= A - B
  else if AOp = '*' then A:= A * B
  else if AOp = 'or' then A:= A or B
  else if AOp = 'xor' then A:= A xor B
  else if AOp = 'and' then A:= A and B
  else if AOp = 'shl' then A:= A shl B
  else if AOp = 'shr' then A:= A shr B
  else if (AOp = 'div') and (B <> 0) then A:= A div B
  else if (AOp = 'mod') and (B <> 0) then A:= A mod B
  else Exit(Fail);
  Result:= INT_MARK + IntToStr(A);
end;

function TConstReader.Sum: string;
begin
  Result:= Product;
  while not FFailed do
    if Take('+') then Result:= Combine('+', Result, Product)
    else if Take('-') then Result:= Combine('-', Result, Product)
    else if TakeWord('or') then Result:= Combine('or', Result, Product)
    else if TakeWord('xor') then Result:= Combine('xor', Result, Product)
    else Break;
end;

function TConstReader.Product: string;
const
  OPS: array[0..4] of string = ('and', 'shl', 'shr', 'div', 'mod');
begin
  Result:= Factor;
  var More: Boolean:= True;
  while More and not FFailed do
  begin
    More:= Take('*');
    if More then Result:= Combine('*', Result, Factor)
    else
      for var Op: string in OPS do
        if TakeWord(Op) then
        begin
          Result:= Combine(Op, Result, Factor);
          More  := True;
          Break;
        end;
  end;
end;

function TConstReader.Factor: string;  // dl:ok too-many-exit-points@a877 -- REVIEWED 2026-12-24 NEWRULE27-A: each exit is one form of a constant
var
  N: Int64;
begin
  if FFailed then Exit('');
  if Take('(') then
  begin
    Result:= Sum;
    if not Take(')') then Result:= Fail;
    Exit;
  end;
  if Take('+') then Exit(Factor);
  if Take('-') then
  begin
    Result:= Factor;
    if IntOf(Result, N) then Exit(INT_MARK + IntToStr(-N));
    if Result.StartsWith(FLOAT_MARK) then
      Exit(FLOAT_MARK + if Result.StartsWith(FLOAT_MARK + '-') then Result.Substring(Length(FLOAT_MARK) + 1) else '-' + Result.Substring(Length(FLOAT_MARK)));
    Exit(Fail);
  end;
  if TakeWord('not') then
  begin
    Result:= Factor;
    { not True and not 1 differ, and the value no longer says which it was }
    if not IntOf(Result, N) or (N = 0) or (N = 1) then Exit(Fail);
    Exit(INT_MARK + IntToStr(not N));
  end;
  Take('');
  if FPos > Length(FText) then Exit(Fail);
  case FText[FPos] of
    '0'..'9', '$', '%': Result:= NumberValue;
    '''', '#'         : Result:= StringValue;
    '['               : Result:= SetValue;
    'A'..'Z', 'a'..'z', '_': Result:= NamedValue;
  else
    Result:= Fail;
  end;
end;

function TConstReader.NumberValue: string;
var
  N: Int64;
  D: Double;
begin
  var From: Integer:= FPos;
  if CharInSet(FText[FPos], ['$', '%']) then
  begin
    Inc(FPos);
    while (FPos <= Length(FText)) and CharInSet(FText[FPos], HEX_DIGITS + ['_']) do Inc(FPos);
    var Radix: string:= Copy(FText, From, FPos - From).Replace('_', '');
    if FText[From] = '%' then
    begin
      N:= 0;
      for var I: Integer:= 2 to Length(Radix) do N:= N * 2 + Ord(Radix[I]) - Ord('0');
      Exit(INT_MARK + IntToStr(N));
    end;
    if not TryStrToInt64(Radix, N) then Exit(Fail);
    Exit(INT_MARK + IntToStr(N));
  end;
  while (FPos <= Length(FText)) and CharInSet(FText[FPos], DIGITS + ['_']) do Inc(FPos);
  if (FPos < Length(FText)) and (FText[FPos] = '.') and CharInSet(FText[FPos + 1], DIGITS) then
  begin
    Inc(FPos);
    while (FPos <= Length(FText)) and CharInSet(FText[FPos], DIGITS + ['_']) do Inc(FPos);
  end;
  if (FPos <= Length(FText)) and CharInSet(FText[FPos], ['e', 'E']) then
  begin
    Inc(FPos);
    if (FPos <= Length(FText)) and CharInSet(FText[FPos], ['+', '-']) then Inc(FPos);
    while (FPos <= Length(FText)) and CharInSet(FText[FPos], DIGITS) do Inc(FPos);
  end;
  var Number: string:= Copy(FText, From, FPos - From).Replace('_', '');
  if TryStrToInt64(Number, N) then Exit(INT_MARK + IntToStr(N));
  if not TryStrToFloat(Number, D, TFormatSettings.Invariant) then Exit(Fail);
  { 1.0 and 1 are one value }
  Result:= if (Frac(D) = 0) and (Abs(D) < MaxInt) then INT_MARK + IntToStr(Trunc(D)) else FLOAT_MARK + FloatToStr(D, TFormatSettings.Invariant);
end;

function TConstReader.StringValue: string;
var
  Code: Int64;
begin
  Result:= TEXT_MARK;
  while (FPos <= Length(FText)) and CharInSet(FText[FPos], ['''', '#']) do
    if FText[FPos] = '#' then
    begin
      var From: Integer:= FPos + 1;
      Inc(FPos);
      if (FPos <= Length(FText)) and (FText[FPos] = '$') then Inc(FPos);
      while (FPos <= Length(FText)) and CharInSet(FText[FPos], if FText[From] = '$' then HEX_DIGITS else DIGITS) do Inc(FPos);
      if not TryStrToInt64(Copy(FText, From, FPos - From), Code) then Exit(Fail);
      Result:= Result + Char(Code);  // dl:ok concat-in-loop@479b -- REVIEWED 2026-12-24 NEWRULE27-A: one constant of the source, a few characters
    end
    else
    begin
      Inc(FPos);
      while (FPos <= Length(FText)) and ((FText[FPos] <> '''') or (Copy(FText, FPos, 2) = '''''')) do
      begin
        Result:= Result + FText[FPos];  // dl:ok concat-in-loop@ff68 -- REVIEWED 2026-12-24 NEWRULE27-A: one constant of the source, a few characters
        Inc(FPos, if FText[FPos] = '''' then 2 else 1);
      end;
      if FPos > Length(FText) then Exit(Fail);
      Inc(FPos);
    end;
end;

function TConstReader.SetValue: string;
begin
  Result:= '';
  if not Take('[') then Exit(Fail);
  var Items: TArray<string>:= nil;
  if not Take(']') then
    repeat
      Items:= Items + [Sum];
      if FFailed then Exit;
    until not Take(',');
  if (Items <> nil) and not Take(']') then Exit(Fail);   { a range: not read }
  TArray.Sort<string>(Items);
  Result:= SET_MARK + string.Join(',', Items);
end;

function TConstReader.NamedValue: string;  // dl:ok too-many-exit-points@bbfa -- REVIEWED 2026-12-24 NEWRULE27-A: each exit is one form of a constant
begin
  var Name: string:= '';
  repeat
    Take('');
    var From: Integer:= FPos;
    while (FPos <= Length(FText)) and CharInSet(FText[FPos], IDENT_PART) do Inc(FPos);
    if (From > Length(FText)) or not CharInSet(FText[From], IDENT_START) then Exit(Fail);
    Name:= Copy(FText, From, FPos - From);   { a unit or enum type in front of the last name does not change the value }
  until not Take('.');
  if SameText(Name, 'False') or SameText(Name, 'nil') then Exit(INT_MARK + '0');
  if SameText(Name, 'True') then Exit(INT_MARK + '1');
  if SameText(Name, 'MaxInt') then Exit(INT_MARK + IntToStr(MaxInt));
  if Take('(') then
  begin
    { TEnum(0) has the ordinal's value; any other call or cast may change it }
    Result:= Sum;
    if not Take(')') then Exit(Fail);
    for var S: TSymbol in NamedInReach(FStore, FFileId, Name) do
      if S.Kind = skEnum then Exit;
    Exit(Fail);
  end;
  Result:= ValueOfName(Name);
end;

{ The expression of a const signature: '= 5', 'string = ''a''', 'Integer = A + 1'. }
function ConstExpr(const ASignature: string): string;
begin
  var P: Integer:= Pos('=', ASignature);
  Result:= if P = 0 then '' else Trim(Copy(ASignature, P + 1, MaxInt));
end;

{ All declarations of the nearest kind that has any -- the enum the value is for, the same file, the units of the project in
  sight, the library -- must agree on the value. }
function TConstReader.ValueOfName(const AName: string): string;
var
  One: string;
begin
  Result:= '';
  for var Store: ISymbolStore in TArray<ISymbolStore>.Create(FStore, FLib) do
  begin
    if Store = nil then Continue;
    var Ranked: array[0..2] of TArray<TSymbol>;
    var Named: TArray<TSymbol>:= Store.FindSymbolsByExactName(AName);
    if Store = FStore then Named:= InReach(FStore, FFileId, Named);
    for var S: TSymbol in Named do
      if S.Kind in [skConstDecl, skEnumValue] then
      begin
        var Rank: Integer:= 2;
        if (S.Kind = skEnumValue) and (FEnum <> '') and SameText(Store.GetSymbolById(S.ParentId).Name, FEnum) then Rank:= 0
        else if (Store = FStore) and (S.FileId = FFileId) then Rank:= 1;
        Ranked[Rank]:= Ranked[Rank] + [S];
      end;
    for var Rank: Integer:= Low(Ranked) to High(Ranked) do
      if Ranked[Rank] <> nil then
      begin
        for var S: TSymbol in Ranked[Rank] do
        begin
          if S.Kind = skEnumValue then One:= if S.Signature = '' then '' else INT_MARK + S.Signature
          else if not TryValue(ConstExpr(S.Signature), if Store = FStore then S.FileId else 0, '', One) then One:= '';
          if (One = '') or ((Result <> '') and (Result <> One)) then Exit(Fail);
          Result:= One;
        end;
        Exit;
      end;
  end;
  if Assigned(FOnMissing) then Result:= FOnMissing(AName);
  if Result = '' then Result:= Fail;
end;

end.
