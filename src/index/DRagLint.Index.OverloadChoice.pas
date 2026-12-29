unit DRagLint.Index.OverloadChoice;

/// <summary>Which overload the types of the arguments prove: how well one argument fits one parameter, and the one candidate that
/// is at least as good as every other for each argument.</summary>
/// <remarks>
/// The orders in FitOf are measured, not remembered: each argument kind was compiled (Delphi 13, Win64) against each pair of 56
/// parameter types, 3,351 pairs that both accept it. Where the compiler reports E2251 the two are a tie here; what was not
/// measured is a doubt. A choice is made only when no doubt can change it. Pure; the resolver supplies the facts.
/// </remarks>

interface

type
  /// <summary>What a type is to overload choice; the last group only describes an argument.</summary>
  TValueKind = (vkUnknown, vkUntyped, vkString, vkWideString, vkAnsiString, vkRawString, vkShortString, vkPChar, vkPAnsiChar, vkChar,
    vkAnsiChar, vkInt, vkNativeInt, vkSingle, vkDouble, vkExtended, vkCurrency, vkDateTime, vkBoolean, vkLongBool, vkVariant, vkPointer,
    vkTypedPointer, vkRoot, vkClass, vkRootInterface, vkInterface, vkClassRef, vkEnum, vkSet, vkRecord, vkDynArray, vkStaticArray,
    vkOpenArray, vkOpenConst, vkProcedure, vkMethodPointer, vkReference, vkTypeParam,
    vkStringLit, vkCharLit, vkIntLit, vkFloatLit, vkNil, vkAddress, vkTypeInfo, vkEmptyList, vkList, vkRoutine, vkMethod, vkAnonymous);
  /// <summary>Some of these kinds, for a test of one argument against a group of types.</summary>
  TValueKinds = set of TValueKind;

  /// <summary>One argument or one parameter type, as far as it is known.</summary>
  TValueFact = record
    /// <summary>vkUnknown when nothing is known.</summary>
    Kind: TValueKind;
    /// <summary>The symbol of the type; 0 when this index holds none.</summary>
    TypeId: Int64;
    /// <summary>The type name in lower case without blanks and unit; tells two types apart when a TypeId is missing.</summary>
    Key: string;
    /// <summary>Integers: the place in the order ShortInt, Byte, SmallInt, Word, Integer, Cardinal, Int64, UInt64.</summary>
    IntIndex: Integer;
    /// <summary>Integers: the lowest value of the type, or a negative literal.</summary>
    Low: Int64;
    /// <summary>Integers: the highest value of the type, or a literal.</summary>
    High: UInt64;
    /// <summary>Arrays, sets and list arguments: the type of an element; vkUnknown when the elements differ.</summary>
    ElementKind: TValueKind;
    /// <summary>The Key of the element.</summary>
    ElementKey: string;
    /// <summary>Procedural types and routines: the parameter types, one `modifier:type;` group each.</summary>
    Params: string;
    /// <summary>Procedural types and routines: True when it returns a value.</summary>
    IsFunction: Boolean;
    /// <summary>The type is written with or contains type parameters: its parts are not compared.</summary>
    IsGeneric: Boolean;
    /// <summary>A record with conversion operators.</summary>
    Converts: Boolean;
    /// <summary>The symbol of `TName = type TClass` when the type is that name and not its target; 0 else. It has the members and
    /// the ancestors of the target, and is not the target: the compiler takes neither for the other (2.13).</summary>
    Twin: Int64;
    /// <summary>A var or out parameter.</summary>
    ByRef: Boolean;
    /// <summary>A parameter whose type names a type parameter of the routine that the compiler finds from the arguments.</summary>
    IsInferred: Boolean;
    /// <summary>A whole number whose range the compiler knows closer than it is known here: an unsigned type may hold it.</summary>
    OpenSign: Boolean;
  end;

  /// <summary>How an argument fits a parameter: never, at a level (0 is its own type), or a doubt.</summary>
  TFitKind = (fkDoubt, fkNever, fkLevel);

  /// <summary>The fit of one argument to one parameter.</summary>
  /// <remarks>Level counts from 0, the best. Worst is larger than Level where the compiler puts the type beside each level between the
  /// two (Currency beside Single, Double and Extended for an integer): those are ties.</remarks>
  TArgumentFit = record
    Kind : TFitKind;
    Level: Integer;
    Worst: Integer;
  end;

const
  /// <summary>Key of a vkIntLit whose value is not known here (SizeOf, the Length of a fixed array): it fits Integer.</summary>
  OPEN_CONSTANT = 'sizeof';
  /// <summary>ADistance of FitOf: the two types are unrelated.</summary>
  UNRELATED_TYPES = -1;
  /// <summary>ADistance of FitOf: a part of the ancestry is in no index.</summary>
  UNKNOWN_DISTANCE = -2;
  /// <summary>Key of a vkFloatLit that is a constant without a written type.</summary>
  FLOAT_CONSTANT = 'const';

/// <summary>The fit of one argument to one parameter.</summary>
/// <param name="AArg">The argument.</param>
/// <param name="AParam">The type of the parameter.</param>
/// <param name="ADistance">Classes, interfaces and class references: the number of ancestors between the two, 0 for the same type,
/// UNRELATED_TYPES or UNKNOWN_DISTANCE.</param>
/// <returns>fkNever only where the compiler refuses the argument.</returns>
function FitOf(const AArg, AParam: TValueFact; ADistance: Integer): TArgumentFit;

/// <summary>The one candidate that the arguments prove.</summary>
/// <param name="AFits">Per candidate, the fit of each argument.</param>
/// <returns>The index of the candidate, or -1 when none is proven.</returns>
/// <remarks>A candidate wins when it refuses no argument and is at least as good as every other possible candidate for each one; when
/// every other candidate refuses an argument, the last one is it: the source compiles.</remarks>
function ProvenCandidate(const AFits: TArray<TArray<TArgumentFit>>): Integer;

/// <summary>True when one fit is a doubt: another way to look at the argument may still decide.</summary>
/// <param name="AFits">As for ProvenCandidate.</param>
/// <returns>False when each fit is known.</returns>
function HasDoubt(const AFits: TArray<TArray<TArgumentFit>>): Boolean;

/// <summary>The fact of a type name that every unit knows: numbers, texts, Boolean, Variant, Pointer, TObject, IInterface, TClass and
/// the dates.</summary>
/// <param name="AKey">The name in lower case, without a unit.</param>
/// <param name="AFact">Out: the fact; vkUnknown when the answer is False.</param>
/// <returns>False for any other name.</returns>
function BuiltinFact(const AKey: string; out AFact: TValueFact): Boolean;

/// <summary>The fact of an integer literal.</summary>
/// <param name="AMagnitude">Its value without the sign.</param>
/// <param name="ANegative">True for a value below zero.</param>
/// <returns>vkIntLit with the value as Low and High; vkUnknown for a value below Low(Int64).</returns>
function IntegerLiteralFact(AMagnitude: UInt64; ANegative: Boolean): TValueFact;

/// <summary>Where one of the words or operators stands outside brackets and literals.</summary>
/// <param name="AText">An expression.</param>
/// <param name="AMarks">Words (letters, matched whole, any case) or operators.</param>
/// <param name="AMark">Out: the mark that was found; empty when there is none.</param>
/// <returns>The position of the first one, or 0.</returns>
function TopLevelMark(const AText: string; const AMarks: array of string; out AMark: string): Integer;

/// <summary>The parts of a list between the commas outside brackets and literals.</summary>
/// <param name="AText">The text between the brackets.</param>
/// <returns>The parts, trimmed; nil for a blank text.</returns>
function ListParts(const AText: string): TArray<string>;

implementation

uses
  System.SysUtils,
  System.StrUtils;

const
  FIT_DOUBT: TArgumentFit = (Kind: fkDoubt; Level: 0; Worst: 0);
  FIT_NEVER: TArgumentFit = (Kind: fkNever; Level: 0; Worst: 0);

  { levels of the parameter types that take a class or interface instance only through a conversion }
  LEVEL_ROOT      = 1000;
  LEVEL_INTERFACE = 2000;
  LEVEL_OTHER     = 3000;
  { between two levels there is room for a type parameter }
  LEVEL_STEP      = 2;

  STRING_KINDS  = [vkString, vkWideString, vkAnsiString, vkRawString, vkShortString];
  FLOAT_KINDS   = [vkSingle, vkDouble, vkExtended, vkCurrency, vkDateTime];
  { a conversion operator or a type nothing is known of can take anything }
  OPEN_KINDS    = [vkUnknown];
  ROUTINE_TYPES = [vkProcedure, vkMethodPointer, vkReference];
  ARRAY_KINDS   = [vkDynArray, vkOpenArray, vkOpenConst];

type
  { one built-in type: its names, its kind and, for a whole number, its place and range }
  TBuiltin = record
    Names: string;
    Kind : TValueKind;
    Index: Integer;
    Low  : Int64;
    High : UInt64;
  end;

const
  BUILTINS: array[0..32] of TBuiltin = (
    (Names: ',string,unicodestring,'; Kind: vkString),
    (Names: ',widestring,'; Kind: vkWideString),
    (Names: ',ansistring,'; Kind: vkAnsiString),
    (Names: ',utf8string,'; Kind: vkAnsiString),
    (Names: ',rawbytestring,'; Kind: vkRawString),
    (Names: ',shortstring,'; Kind: vkShortString),
    (Names: ',pchar,pwidechar,'; Kind: vkPChar),
    (Names: ',pansichar,'; Kind: vkPAnsiChar),
    (Names: ',char,widechar,'; Kind: vkChar),
    (Names: ',ansichar,'; Kind: vkAnsiChar),
    (Names: ',shortint,int8,'; Kind: vkInt; Index: 0; Low: Low(ShortInt); High: High(ShortInt)),
    (Names: ',byte,uint8,'; Kind: vkInt; Index: 1; Low: 0; High: High(Byte)),
    (Names: ',smallint,int16,'; Kind: vkInt; Index: 2; Low: Low(SmallInt); High: High(SmallInt)),
    (Names: ',word,uint16,'; Kind: vkInt; Index: 3; Low: 0; High: High(Word)),
    (Names: ',integer,longint,int32,fixedint,'; Kind: vkInt; Index: 4; Low: Low(Integer); High: High(Integer)),
    (Names: ',cardinal,longword,uint32,dword,fixeduint,'; Kind: vkInt; Index: 5; Low: 0; High: High(Cardinal)),
    (Names: ',int64,'; Kind: vkInt; Index: 6; Low: Low(Int64); High: High(Int64)),
    (Names: ',uint64,'; Kind: vkInt; Index: 7; Low: 0; High: High(UInt64)),
    (Names: ',nativeint,'; Kind: vkNativeInt),
    (Names: ',nativeuint,'; Kind: vkNativeInt),
    (Names: ',single,'; Kind: vkSingle),
    (Names: ',double,real,'; Kind: vkDouble),
    (Names: ',extended,'; Kind: vkExtended),
    (Names: ',currency,'; Kind: vkCurrency),
    (Names: ',tdatetime,tdate,ttime,'; Kind: vkDateTime),
    (Names: ',boolean,'; Kind: vkBoolean),
    (Names: ',bytebool,wordbool,longbool,'; Kind: vkLongBool),
    (Names: ',variant,olevariant,'; Kind: vkVariant),
    (Names: ',pointer,'; Kind: vkPointer),
    (Names: ',tobject,'; Kind: vkRoot),
    (Names: ',iinterface,iunknown,'; Kind: vkRootInterface),
    (Names: ',tclass,'; Kind: vkClassRef),
    (Names: ',pinteger,pbyte,pword,pint64,pdouble,pboolean,pcardinal,psingle,ptypeinfo,presstringrec,'; Kind: vkTypedPointer));

function BuiltinFact(const AKey: string; out AFact: TValueFact): Boolean;
begin
  AFact := Default(TValueFact);
  Result:= AKey <> '';
  if not Result then Exit;
  for var B: TBuiltin in BUILTINS do
    if B.Names.Contains(',' + AKey + ',') then
    begin
      AFact.Kind    := B.Kind;
      { a type of one kind with several names is one type }
      AFact.Key     := if B.Kind in [vkTypedPointer, vkLongBool, vkVariant, vkDateTime, vkNativeInt] then AKey else B.Names.Split([','])[1];
      AFact.IntIndex:= B.Index;
      AFact.Low     := B.Low;
      AFact.High    := B.High;
      Exit(True);
    end;
  Result:= False;
end;

function IntegerLiteralFact(AMagnitude: UInt64; ANegative: Boolean): TValueFact;
begin
  Result:= Default(TValueFact);
  if ANegative and (AMagnitude > UInt64(High(Int64))) then Exit;
  Result.Kind:= vkIntLit;
  Result.Low := if ANegative then -Int64(AMagnitude) else 0;
  Result.High:= if ANegative then 0 else AMagnitude;
end;

function IsWordChar(C: Char): Boolean;
begin
  Result:= CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_']) or (C > #127);
end;

function TopLevelMark(const AText: string; const AMarks: array of string; out AMark: string): Integer;
var
  Depth: Integer;
  I    : Integer;

  function MarkAt(AFrom: Integer): string;
  begin
    Result:= '';
    var AtWord: Boolean:= IsWordChar(AText[AFrom]);
    if AtWord and (AFrom > 1) and (IsWordChar(AText[AFrom - 1]) or (AText[AFrom - 1] = '&')) then Exit;
    for var Mark: string in AMarks do
      if SameText(Copy(AText, AFrom, Length(Mark)), Mark)
         and not (AtWord and (AFrom + Length(Mark) <= Length(AText)) and IsWordChar(AText[AFrom + Length(Mark)])) then Exit(Mark);
  end;

begin
  AMark := '';
  Result:= 0;
  Depth := 0;
  I     := 1;
  while I <= Length(AText) do
  begin
    var C: Char:= AText[I];
    if C = '''' then
    begin
      Inc(I);
      while (I <= Length(AText)) and (AText[I] <> '''') do Inc(I);
    end
    else if CharInSet(C, ['(', '[']) then Inc(Depth)
    else if CharInSet(C, [')', ']']) then Dec(Depth)
    else if Depth = 0 then
    begin
      AMark:= MarkAt(I);
      if AMark <> '' then Exit(I);
    end;
    Inc(I);
  end;
end;

function ListParts(const AText: string): TArray<string>;
var
  Mark: string;
begin
  Result:= nil;
  var Rest: string:= Trim(AText);
  while Rest <> '' do
  begin
    var Comma: Integer:= TopLevelMark(Rest, [','], Mark);
    if Comma = 0 then Exit(Result + [Rest]);
    Result:= Result + [Trim(Copy(Rest, 1, Comma - 1))];
    Rest  := Trim(Copy(Rest, Comma + 1, MaxInt));
  end;
end;

function AtLevel(ALevel: Integer): TArgumentFit;
begin
  Result.Kind := fkLevel;
  Result.Level:= ALevel * LEVEL_STEP;
  Result.Worst:= Result.Level;
end;

{ The place of AKind in AOrder, best first; what one entry holds is a tie. fkNever when no entry holds it. }
function ByOrder(AKind: TValueKind; const AOrder: array of TValueKinds): TArgumentFit;
begin
  for var I: Integer:= 0 to High(AOrder) do
    if AKind in AOrder[I] then Exit(AtLevel(I));
  Result:= FIT_NEVER;
end;

{ The same type, as far as ids and names tell: 1 yes, 0 no, -1 not known. }
function SameType(const AArg, AParam: TValueFact): Integer;
begin
  if (AArg.TypeId > 0) and (AParam.TypeId > 0) then
  begin
    if AArg.TypeId <> AParam.TypeId then Exit(0);
    Exit(if AArg.IsGeneric and AParam.IsGeneric and (AArg.Key <> AParam.Key) then -1 else 1);
  end;
  if (AArg.TypeId = 0) and (AParam.TypeId = 0) and (AArg.Key <> '') and (AArg.Key = AParam.Key) then Exit(1);
  Result:= -1;
end;

{ Beside every level from ALevel to AWorst. }
function Beside(ALevel, AWorst: Integer): TArgumentFit;
begin
  Result      := AtLevel(ALevel);
  Result.Worst:= AWorst * LEVEL_STEP;
end;

{ Currency beside the three float types, the first of them at ALevel. }
function BesideFloats(ALevel: Integer): TArgumentFit;
const
  FLOAT_TYPES = 3;
begin
  Result:= Beside(ALevel, ALevel + FLOAT_TYPES - 1);
end;

function StringFit(const AArg, AParam: TValueFact): TArgumentFit;
begin
  case AArg.Kind of
    vkString: Result:= ByOrder(AParam.Kind, [[vkString], [vkWideString], [vkUntyped], [vkVariant], [], [vkAnsiString, vkRawString], [vkShortString]]);
    vkWideString: Result:= ByOrder(AParam.Kind, [[vkWideString], [vkString], [vkUntyped], [vkVariant], [], [vkAnsiString, vkRawString], [vkShortString]]);
    vkAnsiString: Result:= ByOrder(AParam.Kind, [[vkAnsiString], [vkRawString], [vkString], [vkWideString], [vkUntyped], [vkVariant], [], [vkShortString]]);
    vkRawString: Result:= ByOrder(AParam.Kind, [[vkRawString], [vkAnsiString], [vkString], [vkWideString], [vkUntyped], [vkVariant], [], [vkShortString]]);
    vkStringLit: Result:= ByOrder(AParam.Kind, [[vkString], [vkWideString], [vkPChar], [vkUntyped], [vkVariant], [], [vkPAnsiChar], [vkAnsiString, vkRawString],
      [vkShortString]]);
    vkCharLit: Result:= ByOrder(AParam.Kind, [[vkChar], [vkAnsiChar], [vkString], [vkWideString], [vkPChar], [vkVariant], [], [vkPAnsiChar],
      [vkAnsiString, vkRawString], [vkShortString]]);
    vkChar: Result:= ByOrder(AParam.Kind, [[vkChar], [vkString], [vkWideString], [vkUntyped], [vkVariant], [], [vkAnsiString, vkRawString], [vkShortString]]);
    vkAnsiChar: Result:= ByOrder(AParam.Kind, [[vkAnsiChar], [vkShortString], [vkAnsiString, vkRawString], [vkString], [vkWideString], [vkUntyped], [vkVariant]]);
  else
    { vkPChar: a Pointer is as good as a string and better than nothing measured between them }
    Result:= if AParam.Kind = vkPointer then FIT_DOUBT
      else ByOrder(AParam.Kind, [[vkPChar], [vkString], [vkWideString], [vkUntyped], [], [vkAnsiString, vkRawString], [vkShortString], [vkClassRef]]);
  end;
  { UTF8String is an AnsiString of another type }
  if (Result.Kind = fkLevel) and (Result.Level = 0) and (AArg.Kind = vkAnsiString) and (AArg.Key <> AParam.Key) then Result:= AtLevel(1);
  if (AArg.Kind in [vkCharLit]) and (AParam.Kind = vkUntyped) then Result:= FIT_DOUBT;
  { a single value for an open array of its type }
  if (AParam.Kind = vkOpenArray) and (AArg.Kind not in [vkStringLit, vkCharLit])
     and (AParam.ElementKind not in [vkInt, vkClass, vkRoot, vkInterface, vkPointer, vkBoolean] + FLOAT_KINDS) then
    Result:= if (AArg.Kind = vkString) and (AParam.ElementKind = vkString) then AtLevel(1) else FIT_DOUBT;
end;

{ Whole numbers. The own type first, then a single value as an array of its type, then the types that hold it, the smaller the better. }
function IntegerFit(const AArg, AParam: TValueFact): TArgumentFit; // dl:ok cyclomatic-complexity@3612, too-many-exit-points@1964 -- one line per rule of the compiler, as measured; a split would tear the order apart
const
  LEVEL_HOLDS   = 2;
  LEVEL_FLOAT   = 20;
  LEVEL_LOSSY   = 40;   { a narrower or an unsigned type: the last choice, the wider the better }
  INT_KINDS     = 8;
  INTEGER_INDEX = 4;
  INT64_INDEX   = 6;
  UINT64_INDEX  = 7;
  WIDE_EXTENDED = 3;    { the place of Extended for a value of more than 32 bits }
begin
  { `array of T` is not found from a number }
  if AParam.IsInferred and (AParam.Kind = vkOpenArray) then Exit(FIT_NEVER);
  var IsWide: Boolean:= (AArg.High > High(Cardinal)) or (AArg.Low < Low(Integer));
  if AParam.Kind = vkInt then
  begin
    { as wide as the target: Integer or Int64 }
    if AArg.Kind = vkNativeInt then
      Exit(if AParam.IntIndex < INTEGER_INDEX then AtLevel(LEVEL_LOSSY + INT_KINDS - AParam.IntIndex) else Beside(1, LEVEL_LOSSY));
    if (AArg.Kind = vkInt) and (AArg.IntIndex = AParam.IntIndex) then Exit(AtLevel(0));
    if (AArg.Key = OPEN_CONSTANT) and (AParam.IntIndex < INTEGER_INDEX) or AArg.OpenSign and (AParam.Low = 0) then Exit(FIT_DOUBT);
    { UInt64 takes a signed value of 32 bits after Int64 }
    var Holds: Boolean:= (AParam.Low <= AArg.Low) and (AArg.High <= AParam.High) or (AParam.IntIndex = UINT64_INDEX) and not IsWide;
    Exit(AtLevel(if Holds then LEVEL_HOLDS + AParam.IntIndex else LEVEL_LOSSY + INT_KINDS - AParam.IntIndex));
  end;
  if AParam.Kind = vkNativeInt then
  begin
    if AArg.Kind = vkNativeInt then Exit(if AArg.Key = AParam.Key then AtLevel(0) else FIT_DOUBT);
    if IsWide or (AParam.Key <> 'nativeint') then Exit(FIT_DOUBT);
    Exit(if AArg.Kind = vkIntLit then AtLevel(LEVEL_HOLDS + INT64_INDEX) else Beside(LEVEL_HOLDS + INTEGER_INDEX, LEVEL_HOLDS + INT64_INDEX));
  end;
  if (AParam.Kind = vkOpenArray) and (AArg.Kind <> vkIntLit) and (AParam.ElementKind in [vkUnknown, vkInt, vkNativeInt]) then
  begin
    if (AParam.ElementKind = vkUnknown) or (AParam.ElementKey = '') then Exit(FIT_DOUBT);
    if AArg.Key = AParam.ElementKey then Exit(AtLevel(1));
    { only a value of the very type of the elements; NativeInt has the width of one of two }
    Exit(if (AArg.Kind = vkNativeInt) and not MatchStr(AParam.ElementKey, ['integer', 'int64']) or (AArg.Kind = vkInt) and (AParam.ElementKind = vkInt) then FIT_NEVER else FIT_DOUBT);
  end;
  if AArg.Kind = vkNativeInt then Exit(if AParam.Kind in [vkUntyped, vkVariant] + FLOAT_KINDS then FIT_DOUBT else FIT_NEVER);
  Result:= if IsWide
    then ByOrder(AParam.Kind, [[], [vkUntyped], [vkVariant], [vkExtended], [vkDouble, vkDateTime, vkCurrency], [vkSingle]])
    else ByOrder(AParam.Kind, [[], [vkSingle], [vkDouble, vkDateTime, vkCurrency], [vkExtended], [vkUntyped], [vkVariant]]);
  if Result.Kind = fkLevel then Result:= AtLevel(Result.Level div LEVEL_STEP + LEVEL_FLOAT);
  if AParam.Kind = vkCurrency then Result:= BesideFloats(if IsWide then LEVEL_FLOAT + WIDE_EXTENDED else LEVEL_FLOAT + 1);
end;

function FloatFit(const AArg, AParam: TValueFact): TArgumentFit;
begin
  case AArg.Kind of
    vkSingle: Result:= ByOrder(AParam.Kind, [[vkSingle], [vkDouble, vkDateTime], [vkExtended], [vkUntyped], [vkVariant], [vkCurrency]]);
    vkDouble: Result:= ByOrder(AParam.Kind, [[vkDouble], [vkDateTime], [vkExtended], [vkUntyped], [vkVariant], [vkCurrency, vkSingle]]);
    vkDateTime: Result:= ByOrder(AParam.Kind, [[vkDateTime], [vkDouble], [vkExtended], [vkUntyped], [vkVariant], [vkCurrency, vkSingle]]);
    vkExtended: Result:= ByOrder(AParam.Kind, [[vkExtended], [vkUntyped], [vkVariant], [vkDouble, vkDateTime, vkCurrency], [vkSingle]]);
    vkCurrency: Result:= ByOrder(AParam.Kind, [[vkCurrency], [vkUntyped], [vkVariant], [vkExtended], [vkDouble, vkDateTime], [vkSingle]]);
  else
    { a literal: Extended is not its own type, but nothing goes before it }
    Result:= ByOrder(AParam.Kind, [[vkExtended], [vkVariant], [vkDouble, vkDateTime, vkCurrency], [vkSingle]]);
    { a constant of such a value is another thing to the compiler }
    if AArg.Key = FLOAT_CONSTANT then Exit(ByOrder(AParam.Kind, [[vkCurrency], [vkVariant], [vkExtended], [vkDouble, vkDateTime], [vkSingle]]));
    if AParam.Kind = vkUntyped then Result:= FIT_DOUBT;
  end;
  if (AParam.Kind = vkCurrency) and (AArg.Kind in [vkExtended, vkFloatLit]) then Result:= BesideFloats(Result.Level div LEVEL_STEP);
  if (AParam.Kind = vkOpenArray) and (AParam.ElementKind in [vkUnknown] + FLOAT_KINDS) then Result:= FIT_DOUBT;
end;

{ The parameter lists of a routine and of a procedural type: 1 the same, 0 not, -1 not known. }
function SameParams(const ARoutine, AType: TValueFact): Integer;
begin
  var Mine : TArray<string>:= ARoutine.Params.Split([';'], TStringSplitOptions.ExcludeEmpty);
  var Asked: TArray<string>:= AType.Params.Split([';'], TStringSplitOptions.ExcludeEmpty);
  if (Length(Mine) <> Length(Asked)) or (ARoutine.IsFunction <> AType.IsFunction) then Exit(0);
  if (ARoutine.Params = AType.Params) and not AType.IsGeneric then Exit(1);
  Result:= -1;
end;

function RoutineFit(const AArg, AParam: TValueFact): TArgumentFit; // dl:ok too-many-exit-points@ab4b -- one line per rule of the compiler, as measured; a split would tear the order apart
begin
  if AParam.Kind = vkUntyped then Exit(FIT_DOUBT);
  if AArg.Kind in ROUTINE_TYPES then
  begin
    if AParam.Kind = AArg.Kind then
    begin
      var Same: Integer:= SameType(AArg, AParam);
      if Same = 1 then Exit(AtLevel(0));
      Exit(FIT_DOUBT);
    end;
    if AParam.Kind <> vkReference then Exit(if AParam.Kind in ROUTINE_TYPES then FIT_NEVER else FIT_DOUBT);
  end;
  { a function without its arguments may be called: its result is the argument then }
  if AParam.Kind not in ROUTINE_TYPES then Exit(if AArg.IsFunction and (AArg.Kind <> vkAnonymous) then FIT_DOUBT else FIT_NEVER);
  var Same: Integer:= SameParams(AArg, AParam);
  if Same = 0 then Exit(FIT_NEVER);
  case AArg.Kind of
    vkRoutine: Result:= ByOrder(AParam.Kind, [[], [vkProcedure], [vkReference]]);
    vkMethod: Result:= ByOrder(AParam.Kind, [[], [vkMethodPointer], [vkReference]]);
    vkAnonymous: Result:= ByOrder(AParam.Kind, [[], [vkReference]]);
  else Result:= AtLevel(1);
  end;
  if (Same < 0) and (Result.Kind = fkLevel) then Result:= FIT_DOUBT;
end;

{ A list in brackets: a set or an array. Two of them are never told apart by the level alone unless the compiler does. }
function ListFit(const AArg, AParam: TValueFact): TArgumentFit; // dl:ok cyclomatic-complexity@c7c0, too-many-exit-points@78c4 -- one line per rule of the compiler, as measured; a split would tear the order apart
const
  LEVEL_THIRD = 3; { behind an open array and a dynamic array of the type }
begin
  if AParam.Kind not in ARRAY_KINDS + [vkSet, vkUntyped, vkVariant] then Exit(FIT_NEVER);
  if AParam.Kind in [vkUntyped, vkVariant] then Exit(FIT_DOUBT);
  if (AArg.Kind = vkEmptyList) or (AArg.ElementKind = vkUnknown) then Exit(FIT_DOUBT);
  Result:= FIT_DOUBT;
  case AArg.ElementKind of
    vkString, vkStringLit:
      begin
        if AParam.Kind = vkSet then Exit(FIT_NEVER);
        if (AParam.Kind <> vkOpenConst) and (AParam.ElementKind not in STRING_KINDS + [vkUnknown, vkVariant, vkPChar, vkRecord]) then Exit(FIT_NEVER);
        if AParam.ElementKind = vkString then Result:= AtLevel(if AParam.Kind = vkOpenArray then 1 else 2);
        if AParam.Kind = vkOpenConst then Result:= AtLevel(if AArg.ElementKind = vkString then LEVEL_THIRD else 1);
      end;
    vkCharLit, vkChar:
      begin
        if AParam.Kind = vkSet then Exit(if AParam.ElementKind in [vkUnknown, vkChar, vkAnsiChar] then FIT_DOUBT else FIT_NEVER);
        if (AParam.Kind <> vkOpenConst)
           and (AParam.ElementKind not in STRING_KINDS + [vkUnknown, vkVariant, vkPChar, vkRecord, vkChar, vkAnsiChar]) then Exit(FIT_NEVER);
        if (AParam.Kind = vkOpenArray) and (AParam.ElementKind = vkChar) then Result:= AtLevel(1)
        else if (AParam.Kind = vkOpenConst) or (AParam.Kind = vkOpenArray) and (AParam.ElementKind = vkString) then Result:= AtLevel(2)
        else if AParam.ElementKind = vkString then Result:= AtLevel(LEVEL_THIRD);
      end;
    vkEnum:
      begin
        if AParam.Kind = vkOpenConst then Exit(FIT_NEVER);
        if (AParam.ElementKind = vkUnknown) or (AParam.ElementKey = '') then Exit(FIT_DOUBT);
        if (AParam.ElementKind <> vkEnum) or (AParam.ElementKey <> AArg.ElementKey) then Result:= FIT_NEVER;
      end;
    vkInt, vkIntLit, vkClass, vkRoot:
      if (AParam.Kind <> vkOpenConst) and (AParam.ElementKind in STRING_KINDS + [vkEnum, vkBoolean, vkChar, vkAnsiChar]) then Result:= FIT_NEVER;
  end;
end;

function ArrayFit(const AArg, AParam: TValueFact): TArgumentFit;
const
  LEVEL_VARIANT = 3; { behind an array, a Pointer and an untyped parameter }
begin
  case AParam.Kind of
    vkUntyped: Result:= AtLevel(2);
    vkVariant: Result:= if AArg.Kind = vkDynArray then AtLevel(LEVEL_VARIANT) else FIT_NEVER;
    vkPointer: Result:= if AArg.Kind = vkDynArray then AtLevel(1) else FIT_NEVER; { with an open array it is E2251 }
    vkOpenArray:
      if (AArg.ElementKey = '') or (AParam.ElementKey = '') or AParam.IsGeneric then Result:= FIT_DOUBT
      else Result:= if AArg.ElementKey = AParam.ElementKey then AtLevel(1) else FIT_DOUBT;
    vkDynArray:
      begin
        if (AArg.Kind = vkDynArray) and (AArg.Key <> '') and (AArg.Key = AParam.Key) then Exit(AtLevel(0));
        Result:= FIT_DOUBT;
      end;
    vkStaticArray: { a fixed array goes only to its own type }
      Result:= if (AArg.Kind = vkStaticArray) and (AArg.Key <> '') and (AArg.Key = AParam.Key) and (AArg.TypeId = AParam.TypeId) then AtLevel(0) else FIT_DOUBT;
    vkUnknown, vkString, vkWideString, vkAnsiString, vkRawString, vkShortString, vkPChar, vkPAnsiChar, vkRecord:
      Result:= FIT_DOUBT; { an array of Char is one to them }
  else Result:= FIT_NEVER;
  end;
  if AArg.Kind = vkDynArray then
    if AParam.Kind in STRING_KINDS + [vkPChar, vkPAnsiChar] then Result:= FIT_NEVER;
end;

function InstanceFit(const AArg, AParam: TValueFact; ADistance: Integer): TArgumentFit; // dl:ok cyclomatic-complexity@af0c -- one line per rule of the compiler, as measured; a split would tear the order apart
begin
  Result:= FIT_NEVER;
  case AArg.Kind of
    vkClass, vkRoot:
      case AParam.Kind of
        vkRoot: Result:= AtLevel(if AArg.Kind = vkRoot then 0 else LEVEL_ROOT);
        vkClass, vkInterface:
          if ADistance = UNKNOWN_DISTANCE then Result:= FIT_DOUBT
          { a generic ancestor beside TObject is E2251 }
          else if (ADistance > 0) and AParam.IsGeneric then Result:= FIT_DOUBT
          else if ADistance >= 0 then Result:= AtLevel(ADistance + (if AParam.Kind = vkInterface then LEVEL_INTERFACE else 0));
        vkRootInterface: Result:= if ADistance >= 0 then AtLevel(LEVEL_OTHER - 1) else if ADistance = UNKNOWN_DISTANCE then FIT_DOUBT else FIT_NEVER;
        vkPointer: Result:= AtLevel(LEVEL_OTHER);
        vkUntyped: Result:= AtLevel(LEVEL_OTHER + 1);
        vkOpenArray: if AParam.ElementKind in [vkUnknown, vkClass, vkRoot, vkInterface] then Result:= FIT_DOUBT;
      end;
    vkInterface, vkRootInterface:
      case AParam.Kind of
        vkInterface:
          if ADistance = UNKNOWN_DISTANCE then Result:= FIT_DOUBT
          else if (ADistance > 0) and AParam.IsGeneric then Result:= FIT_DOUBT
          else if ADistance >= 0 then Result:= AtLevel(ADistance);
        vkRootInterface: Result:= AtLevel(if AArg.Kind = vkRootInterface then 0 else LEVEL_ROOT);
        vkUntyped: Result:= AtLevel(LEVEL_OTHER);
        vkVariant: Result:= AtLevel(LEVEL_OTHER + 1);
        vkPointer: Result:= AtLevel(LEVEL_OTHER + 2);
        vkRoot, vkClass: Result:= FIT_NEVER;
      end;
  else { a class reference }
    case AParam.Kind of
      vkClassRef: Result:= if ADistance = UNKNOWN_DISTANCE then FIT_DOUBT else if ADistance >= 0 then AtLevel(ADistance) else FIT_NEVER;
      vkPointer: Result:= AtLevel(LEVEL_OTHER);
      vkUntyped: Result:= AtLevel(LEVEL_OTHER + 1);
    end;
  end;
end;

{ An enumeration, a set or a record: its own type, an untyped parameter, a Variant for an enumeration. }
function NamedValueFit(const AArg, AParam: TValueFact): TArgumentFit;
begin
  if (AParam.Kind = vkUntyped) then Exit(AtLevel(1));
  if (AArg.Kind = vkRecord) and AArg.Converts and (AParam.Kind <> vkRecord) then Exit(FIT_DOUBT);
  if (AArg.Kind = vkEnum) and (AParam.Kind = vkVariant) then Exit(AtLevel(2));
  if AParam.Kind <> AArg.Kind then
    Exit(if (AParam.Kind = vkOpenArray) and (AParam.ElementKind in [vkUnknown, AArg.Kind]) then FIT_DOUBT else FIT_NEVER);
  case SameType(AArg, AParam) of
    1: Result:= AtLevel(0);
    0: Result:= if AArg.Converts or AParam.Converts then FIT_DOUBT else FIT_NEVER;
  else Result:= FIT_DOUBT;
  end;
end;

function PointerFit(const AArg, AParam: TValueFact): TArgumentFit;
const
  POINTERS = [vkTypedPointer, vkPChar, vkPAnsiChar];
begin
  case AArg.Kind of
    vkTypedPointer:
      begin
        Result:= ByOrder(AParam.Kind, [[], [vkPointer], [vkUntyped], [vkClassRef]]);
        if AParam.Kind in POINTERS then
          case SameType(AArg, AParam) of
            1: Result:= AtLevel(0);
            0: Result:= FIT_NEVER;
          else Result:= if (AArg.Key <> '') and (AArg.Key = AParam.Key) then AtLevel(0) else FIT_DOUBT;
          end;
      end;
    vkNil:
      begin
        Result:= ByOrder(AParam.Kind, [[vkPointer], POINTERS, [vkProcedure, vkMethodPointer], [vkClass], [vkRoot], [vkInterface, vkReference, vkRootInterface],
          [vkClassRef], [vkDynArray]]);
      end;
    vkTypeInfo:
      { the other pointers follow PTypeInfo or tie with it }
      Result:= ByOrder(AParam.Kind, [[vkPointer], POINTERS, [vkProcedure], [vkClass], [vkClassRef], [vkRoot]]);
  else
    Result:= ByOrder(AParam.Kind, [[vkPointer], POINTERS, [vkProcedure], [vkClass], [vkClassRef], [vkRoot], [vkUntyped]]);
    { the address of a routine is a procedural value too }
    if (AArg.Kind = vkAddress) and (AParam.Kind in ROUTINE_TYPES + [vkUntyped]) then Result:= FIT_DOUBT;
  end;
end;

{ A type parameter of the routine itself, without type arguments at the call: it becomes the type of the argument. It goes behind that
  type, its ancestors and the few conversions the compiler takes for equal, and before every other conversion. }
function TypeParamFit(const AArg: TValueFact): TArgumentFit;

  { behind the level ALevel and before AWorst, which are levels of the other parameters }
  function Behind(ALevel, AWorst: Integer): TArgumentFit;
  begin
    Result.Kind := fkLevel;
    Result.Level:= ALevel * LEVEL_STEP + 1;
    Result.Worst:= AWorst * LEVEL_STEP - 1;
  end;

const
  ARRAY_LEVEL   = 1; { an open array of the type, a Pointer for a dynamic array }
  STRING_LEVEL  = 2; { string, for a character literal }
  VARIANT_LEVEL = 5; { Variant, for a character literal }
  UNTYPED_LEVEL = 6; { an untyped parameter, for a Pointer }
begin
  case AArg.Kind of
    vkClass, vkRoot, vkInterface, vkRootInterface: Result:= Behind(LEVEL_OTHER - 1, LEVEL_OTHER + (if AArg.Kind in [vkClass, vkRoot] then 1 else 0));
    vkString, vkAnsiString, vkWideString, vkRawString, vkBoolean, vkEnum, vkSet, vkRecord, vkSingle, vkDouble, vkExtended, vkCurrency, vkDateTime:
      Result:= Behind(0, 1);
    vkCharLit: Result:= Behind(STRING_LEVEL, VARIANT_LEVEL);
    vkChar, vkInt, vkDynArray: Result:= Behind(ARRAY_LEVEL, ARRAY_LEVEL + 1);
    vkPointer: Result:= Behind(0, UNTYPED_LEVEL);
    vkTypedPointer: Result:= Behind(0, 2);
  else Result:= FIT_DOUBT;
  end;
end;

function FitOf(const AArg, AParam: TValueFact; ADistance: Integer): TArgumentFit; // dl:ok cyclomatic-complexity@dc19, too-many-exit-points@676a -- one line per rule of the compiler, as measured; a split would tear the order apart
begin
  if AParam.Kind = vkTypeParam then
    { with a constraint it may refuse what is no class }
    Exit(if AParam.ByRef or AParam.Converts and (AArg.Kind not in [vkClass, vkRoot]) then FIT_DOUBT else TypeParamFit(AArg));
  if (AArg.Kind in OPEN_KINDS) or (AParam.Kind in OPEN_KINDS) then
    Exit(if (AArg.Kind = AParam.Kind) and (AArg.TypeId = 0) and (AParam.TypeId = 0) and (AArg.Key <> '') and (AArg.Key = AParam.Key) then AtLevel(0)
      else FIT_DOUBT);
  if AParam.ByRef then
  begin
    { a variable of exactly this type; anything else is refused, and an expression always is }
    if AParam.Kind = vkUntyped then Exit(AtLevel(LEVEL_OTHER));
    if AArg.Kind >= vkStringLit then Exit(FIT_NEVER);
    if (AParam.Kind = vkOpenArray) or AParam.IsGeneric or (AArg.Key = '') then Exit(FIT_DOUBT);
    if AArg.Key = AParam.Key then Exit(AtLevel(0));
    Exit(if (AArg.Kind = vkInt) and (AParam.Kind = vkInt) and (AArg.IntIndex = AParam.IntIndex) then AtLevel(0)
      else if AArg.Kind <> AParam.Kind then FIT_NEVER else FIT_DOUBT);
  end;
  { an Implicit operator is behind every built-in conversion, but its operand type is not read }
  if (AParam.Kind = vkRecord) and AParam.Converts and (AArg.Kind <> vkRecord) then Exit(FIT_DOUBT);
  case AArg.Kind of
    vkString, vkWideString, vkAnsiString, vkRawString, vkStringLit, vkCharLit, vkChar, vkAnsiChar, vkPChar: Result:= StringFit(AArg, AParam);
    vkInt, vkNativeInt, vkIntLit: Result:= IntegerFit(AArg, AParam);
    vkSingle, vkDouble, vkExtended, vkCurrency, vkDateTime, vkFloatLit: Result:= FloatFit(AArg, AParam);
    vkBoolean: Result:= ByOrder(AParam.Kind, [[vkBoolean], [vkLongBool], [vkUntyped], [vkVariant]]);
    vkLongBool: Result:= ByOrder(AParam.Kind, [[], [vkBoolean, vkLongBool], [vkUntyped], [vkVariant]]);
    vkVariant: Result:= if AParam.Kind = vkVariant then (if AArg.Key = AParam.Key then AtLevel(0) else FIT_DOUBT) else FIT_DOUBT;
    vkPointer, vkTypedPointer, vkNil, vkAddress, vkTypeInfo: Result:= PointerFit(AArg, AParam);
    vkClass, vkRoot, vkInterface, vkRootInterface, vkClassRef: Result:= InstanceFit(AArg, AParam, ADistance);
    vkEnum, vkSet, vkRecord: Result:= NamedValueFit(AArg, AParam);
    vkDynArray, vkStaticArray, vkOpenArray: Result:= ArrayFit(AArg, AParam);
    vkEmptyList, vkList: Result:= ListFit(AArg, AParam);
    vkProcedure, vkMethodPointer, vkReference, vkRoutine, vkMethod, vkAnonymous: Result:= RoutineFit(AArg, AParam);
  else Result:= FIT_DOUBT;
  end;
end;

{ W is at least as good as D: D refuses the argument, W is its own type, or both levels are known. }
function AtLeastAsGood(const W, D: TArgumentFit): Boolean;
begin
  Result:=
    if D.Kind = fkNever then True
    else if W.Kind <> fkLevel then False
    else if W.Worst = 0 then True
    else (D.Kind = fkLevel) and ((W.Worst < D.Level) or (W.Level = W.Worst) and (D.Level = D.Worst) and (W.Level = D.Level));
end;

function Refuses(const AFits: TArray<TArgumentFit>): Boolean;
begin
  Result:= False;
  for var Fit: TArgumentFit in AFits do Result:= Result or (Fit.Kind = fkNever);
end;

function HasDoubt(const AFits: TArray<TArray<TArgumentFit>>): Boolean;
begin
  Result:= False;
  for var Row: TArray<TArgumentFit> in AFits do
    for var Fit: TArgumentFit in Row do Result:= Result or (Fit.Kind = fkDoubt);
end;

function ProvenCandidate(const AFits: TArray<TArray<TArgumentFit>>): Integer;

  function Beats(const W, D: TArray<TArgumentFit>): Boolean;
  begin
    if Refuses(D) then Exit(True);
    var Better: Boolean:= False;
    for var I: Integer:= 0 to High(W) do
    begin
      if not AtLeastAsGood(W[I], D[I]) then Exit(False);
      Better:= Better or not AtLeastAsGood(D[I], W[I]);
    end;
    Result:= Better;
  end;

begin
  Result:= -1;
  for var W: Integer:= 0 to High(AFits) do
  begin
    var Wins: Boolean:= not Refuses(AFits[W]);
    for var D: Integer:= 0 to High(AFits) do
      Wins:= Wins and ((D = W) or Beats(AFits[W], AFits[D]));
    if Wins then Exit(W);
  end;
end;

end.
