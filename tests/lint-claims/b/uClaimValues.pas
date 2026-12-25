unit uClaimValues;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

uses
  System.Classes,
  System.Generics.Collections;

type
  TWeekDay = (wdMon, wdTue, wdWed);
  TShape = class
  private
    FSide: Double;
    FArea: Double;
    FText: string;
    FRows: TList<Integer>;
    FActive: Boolean;
    function Scale(pBy: Integer): Double;
  public
    constructor Create;
    procedure Reset;
    procedure Loops(pList: TStringList; const pItems: TArray<Integer>; const pText: string);
    procedure Membership(pNumber: Integer; pByte: Byte);
    procedure Equality(pNumber, pMask: Integer);
    function Floats(pA, pB: Double; pCount: Integer): Integer;
    procedure Booleans(pA, pB: Boolean);
    procedure FirstChar(const pText: string; var pItems: TArray<Integer>);
    procedure Asserts(pCount: Integer; pList: TStringList);
    procedure Chars(pLetter: Char; const pText: string);
    procedure Dates(pWhen: TDateTime; const pText: string);
    procedure Calls(pList: TStringList; pRows: TList<Integer>);
    procedure Formats(const pName: string; pCount: Integer);
    procedure Choices(pFlag: Boolean; pList: TStringList);
    procedure Encodings(pList: TStringList; const pFile: string);
    procedure LastItems(pRows: TList<Integer>; pObjects: TObjectList<TStringList>; pItems: TStringList);
    procedure Again(pShape: TShape);
    procedure Pointers(pObject: TObject; pData: Pointer; pSize: NativeInt);
    procedure Powers(pBase, pExponent: Single);
    procedure Casts(pName: string; pCount: Integer; pList: TStringList);
    procedure Brackets(pA, pB: Integer);
    procedure Sorted(const pText: string);
    procedure Take(pCount: Integer);
  end;

const
  LONG_NUMBER = 1000000; //~T:digit-separator
  LONG_MASK: Int64 = 123456789; //~V:digit-separator
  SHORT_NUMBER = 1000; //~N:digit-separator
  SPLIT_NUMBER = 1_000_000; //~N:digit-separator

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Math;

constructor TShape.Create;
begin
  inherited Create;
  FRows:= TList<Integer>.Create;
end;

procedure TShape.Reset;
begin
  FArea:= 0;
end;

function TShape.Scale(pBy: Integer): Double;
begin
  Result:= FSide * pBy;
end;

procedure TShape.Take(pCount: Integer);
begin
  FSide:= pCount;
end;

procedure TShape.Loops(pList: TStringList; const pItems: TArray<Integer>; const pText: string);
var
  I: Integer;
begin
  for I:= 0 to pList.Count do //~T:loop-past-end
    FText:= pList[I];
  for I:= 0 to Length(pItems) do //~V:loop-past-end
    Take(pItems[I]);
  for I:= 0 to FRows.Count do //~V:loop-past-end
    Take(FRows[I]);
  for I:= Low(pItems) to High(pItems) + 1 do //~V:loop-past-end
    Take(pItems[I]);
  for I:= pList.Count downto 0 do //~V:loop-past-end
    FText:= pList[I];
  I:= 0;
  while I <= pList.Count do //~G:loop-past-end
  begin
    FText:= pList[I];
    Inc(I);
  end;
  for I:= 0 to pList.Count - 1 do //~N:loop-past-end
    FText:= pList[I];
  for I:= 1 to Length(pText) do //~N:loop-past-end
    FText:= pText[I];
end;

procedure TShape.Membership(pNumber: Integer; pByte: Byte);
begin
  if not pNumber in [1, 2] then //~T:not-in
    Reset;
  while not pByte in [0..9] do //~V:not-in
    Dec(pByte);
  FActive:= not pNumber in [3, 4]; //~V:not-in
  if not (pNumber in [1, 2]) then //~N:not-in
    Reset;
end;

procedure TShape.Equality(pNumber, pMask: Integer);
begin
  if not pNumber = 5 then //~T:bitwise-not
    Reset;
  if not pMask > pNumber then //~V:bitwise-not
    Reset;
  FActive:= not pMask <> 0; //~V:bitwise-not
  if not (pNumber = 5) then //~N:bitwise-not
    Reset;
  if (pNumber and not pMask) = 0 then //~N:bitwise-not
    Reset;
end;

function TShape.Floats(pA, pB: Double; pCount: Integer): Integer;
var
  Rate: Single;
begin
  Result:= 0;
  Rate:= 0.5;
  if pA = pB then //~T:float-equality
    Inc(Result);
  if FSide <> FArea then //~V:float-equality
    Inc(Result);
  if Rate = 0.1 then //~V:float-equality
    Inc(Result);
  if Scale(2) = pA * 3 then //~V*:float-equality
    Inc(Result);
  if SameValue(pA, pB) then //~N:float-equality
    Inc(Result);
  if pCount = Result then //~N:float-equality
    Inc(Result);
end;

procedure TShape.Booleans(pA, pB: Boolean);
begin
  if pA = True then //~T:boolean-literal
    Reset;
  if pA and (pB = False) then //~V:boolean-literal
    Reset;
  if FActive <> true then //~V:boolean-literal
    Reset;
  while True = pA do //~V:boolean-literal
    pA:= pB;
  FActive:= (pA = pB); //~N:boolean-literal
end;

procedure TShape.FirstChar(const pText: string; var pItems: TArray<Integer>);
var
  Buffer: string;
begin
  Buffer:= pText;
  Move(Buffer[1], pItems[0], 2);
  CopyMemory(@pItems[0], @Buffer[1], 2); //~T:first-char
  CopyMemory(@pItems[0], @pText[1], 2); //~V:first-char
  CopyMemory(@pItems[0], @FText[1], 2); //~V*:first-char
  CopyMemory(@pItems[1], @pItems[1], 2); //~N:first-char
  CopyMemory(@pItems[0], PChar(Buffer), 2); //~N:first-char
end;

procedure TShape.Asserts(pCount: Integer; pList: TStringList);
begin
  Assert(pCount > 0); //~T:assert-message
  Assert(Assigned(pList)); //~V:assert-message
  assert(pList.IndexOf('a,b') >= 0); //~V:assert-message
  Assert(pCount > 0, 'count'); //~N:assert-message
end;

procedure TShape.Chars(pLetter: Char; const pText: string);
var
  Ansi: AnsiChar;
begin
  OutputDebugString(PChar(pLetter)); //~T:char-pointer
  OutputDebugString(PWideChar(pText[1])); //~V:char-pointer
  Ansi:= 'a';
  OutputDebugStringA(PAnsiChar(Ansi)); //~V:char-pointer
  OutputDebugString(PChar(pText)); //~N:char-pointer
  OutputDebugString(PChar(string(pLetter))); //~N:char-pointer
end;

procedure TShape.Dates(pWhen: TDateTime; const pText: string);
var
  Settings: TFormatSettings;
begin
  Settings:= TFormatSettings.Invariant;
  FText:= DateToStr(pWhen); //~T:date-format
  FText:= FormatDateTime('dd/mm/yyyy', pWhen); //~G:date-format
  pWhen:= StrToDate(pText); //~V:date-format
  FText:= System.SysUtils.DateTimeToStr(pWhen); //~V:date-format
  FText:= datetostr(pWhen); //~V:date-format
  if TryStrToDate(pText, pWhen) then //~G:date-format
    Reset;
  FText:= DateToStr(pWhen, Settings); //~N:date-format
  FText:= FormatDateTime('dd/mm/yyyy', pWhen, Settings); //~N:date-format
end;

procedure TShape.Calls(pList: TStringList; pRows: TList<Integer>);
begin
  Reset(); //~T:empty-arguments
  pList.Clear(); //~V:empty-arguments
  FText:= pList[0].ToUpper(); //~V:empty-arguments
  Reset; //~N:empty-arguments
  Take(1); //~N:empty-arguments
  Take(pRows.Items[0]); //~T#:default-property
  FText:= pList.Strings[2]; //~V#:default-property
  FRows.Items[1]:= 5; //~V#:default-property
  Take(pRows[0]); //~N:default-property
  FText:= pList.Names[0]; //~N:default-property
end;

procedure TShape.Formats(const pName: string; pCount: Integer);
begin
  FText:= Format('%q', [pName]); //~T:format-valid
  FText:= Format('100% of %d', [pCount]); //~V:format-valid
  raise Exception.CreateFmt('row %y failed', [pCount]); //~V:format-valid
  FText:= Format('%s: %d%%', [pName, pCount]); //~N:format-valid
  FText:= Format('%-10.3s|%*d', [pName, 5, pCount]); //~N:format-valid
end;

procedure TShape.Choices(pFlag: Boolean; pList: TStringList);
begin
  FText:= IfThen(pList <> nil, pList.Text, ''); //~T:ifthen-both
  Take(IfThen(pFlag, pList.Add('a'), 0)); //~V:ifthen-both
  Take(System.Math.IfThen(pFlag, 0, pList.Add('b'))); //~V:ifthen-both
  Take(IfThen(pFlag, pList.Count, 0)); //~N:ifthen-both
  FText:= IfThen(pFlag, 'yes', 'no'); //~N:ifthen-both
end;

procedure TShape.Encodings(pList: TStringList; const pFile: string);
var
  Lines: TStringList;
  Reader: TStreamReader;
begin
  pList.LoadFromFile(pFile); //~T:default-encoding
  Lines:= TStringList.Create;
  try
    Lines.SaveToFile(pFile); //~V:default-encoding
    Lines.LoadFromFile(ChangeFileExt(pFile, '.ini')); //~V:default-encoding
    Lines.LoadFromFile(pFile, TEncoding.UTF8); //~N:default-encoding
  finally
    Lines.Free;
  end;
  Reader:= TStreamReader.Create(pFile, TEncoding.UTF8);
  Reader.Free;
end;

procedure TShape.LastItems(pRows: TList<Integer>; pObjects: TObjectList<TStringList>; pItems: TStringList);
begin
  Take(pRows[pRows.Count - 1]); //~T:last-element
  pObjects[pObjects.Count - 1].Clear; //~V:last-element
  Take(FRows[FRows.Count - 1]); //~V*:last-element
  Take(FRows[pRows.Count - 1]); //~N:last-element
  FText:= pItems[pItems.Count - 1]; //~N:last-element
end;

procedure TShape.Again(pShape: TShape);
var
  Other: TShape;
begin
  Other:= TShape.Create; //~N:ctor-on-instance
  Other.Create; //~T:ctor-on-instance
  pShape.Create; //~V:ctor-on-instance
  Other:= pShape.Create; //~G:ctor-on-instance
  Other.Reset;
  EConvertError.Create('bad number'); //~T:missing-raise
  if FActive then
    EInOutError.CreateFmt('file %s', [FText]); //~V:missing-raise
  Exception.Create('plain'); //~V:missing-raise
  raise EConvertError.Create('raised'); //~N:missing-raise
end;

procedure TShape.Pointers(pObject: TObject; pData: Pointer; pSize: NativeInt);
var
  Value: Integer;
  Wide: Int64;
  Size: NativeInt;
begin
  Value:= Integer(pData); //~T:pointer-cast
  Value:= Integer(pObject); //~V:pointer-cast
  Take(Cardinal(pData)); //~V:pointer-cast
  Take(LongInt(@Value)); //~V:pointer-cast
  Take(Integer(PChar(FText))); //~V:pointer-cast
  Size:= NativeInt(pData); //~N:pointer-cast
  pData:= Pointer(Value); //~G:int-to-pointer
  pObject:= TObject(Value); //~G:int-to-pointer
  pData:= Pointer(Size); //~N:int-to-pointer
  Take(Integer(pSize)); //~T:native-cast
  Value:= Cardinal(Size); //~V:native-cast
  Value:= pSize; //~T*:native-truncation
  Take(Size); //~V*:native-truncation
  Wide:= pSize; //~N:native-truncation
  Value:= Wide; //~V*:native-truncation
  Take(Value);
end;

procedure TShape.Powers(pBase, pExponent: Single);
var
  Wide: Double;
  Sum: Extended;
begin
  Wide:= Power(pBase, pExponent); //~T*:single-overload
  FArea:= Power(pBase, pExponent) * 2; //~V*:single-overload
  Sum:= Wide + Sin(pBase); //~N:single-overload
  FArea:= Sum + Power(Wide, Wide); //~N:single-overload
end;

procedure TShape.Casts(pName: string; pCount: Integer; pList: TStringList);
begin
  FText:= string(pName); //~G:redundant-cast
  Take(Integer(pCount)); //~G:redundant-cast
  TStringList(pList).Clear; //~V:redundant-cast
  TStrings(pList).Clear; //~N:redundant-cast
end;

procedure TShape.Brackets(pA, pB: Integer);
begin
  Take((pA)); //~T:redundant-brackets
  Take(((pA + pB)) * 2); //~V:redundant-brackets
  if ((pA > pB)) then //~V:redundant-brackets
    Reset;
  FText:= (pA + pB).ToString; //~N:redundant-brackets
  Take((pA + pB) * 2); //~N:redundant-brackets
end;

procedure TShape.Sorted(const pText: string);
var
  Names, Later, Good: TStringList;
begin
  Names:= TStringList.Create;
  Later:= TStringList.Create;
  Good:= TStringList.Create;
  try
    Names.Duplicates:= dupIgnore; //~T:duplicates-unsorted
    Names.Add(pText);
    Later.CaseSensitive:= False;
    Later.Duplicates:= TDuplicates.dupError; //~V:duplicates-unsorted
    Later.Add(pText);
    Good.Sorted:= True;
    Good.Duplicates:= dupIgnore; //~N:duplicates-unsorted
    Good.Add(pText);
  finally
    Names.Free;
    Later.Free;
    Good.Free;
  end;
end;

procedure KeepSorted(const pText: string);
begin
  var Items: TStringList:= TStringList.Create;
  try
    Items.Duplicates:= dupIgnore; //~G:duplicates-unsorted
    Items.Add(pText);
  finally
    Items.Free;
  end;
end;

procedure MathDays(pDay: TWeekDay);
begin
  if pDay = wdMon then
    KeepSorted('mon');
end;

initialization
  MathDays(wdTue);

end.
