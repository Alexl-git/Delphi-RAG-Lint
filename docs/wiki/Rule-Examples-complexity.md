# Rule examples: complexity

All groups: [Rule examples](Rule-Examples).

## boolean-expression-complexity

Boolean expression has more than N and/or/xor operators

Nobody can check eight conditions in one line. Parts with a name can be read, tested and changed one by one.

Default: ON, info.

**Wrong**

```pascal
type
  TOrder = record
    Paid, InStock, Blocked, Abroad, HasPapers, Weekend, Express, Test: Boolean;
  end;

function CanShip(const AOrder: TOrder): Boolean;
begin
  Result := AOrder.Paid and AOrder.InStock and not AOrder.Blocked and not AOrder.Test and
    (not AOrder.Abroad or AOrder.HasPapers) and (not AOrder.Weekend or AOrder.Express);
end;
```

**Right**

```pascal
type
  TOrder = record
    Paid, InStock, Blocked, Abroad, HasPapers, Weekend, Express, Test: Boolean;
  end;

function CanShip(const AOrder: TOrder): Boolean;
var
  OrderReady: Boolean;
  PapersReady: Boolean;
  DayAllowed: Boolean;
begin
  OrderReady := AOrder.Paid and AOrder.InStock and not AOrder.Blocked and not AOrder.Test;
  PapersReady := not AOrder.Abroad or AOrder.HasPapers;
  DayAllowed := not AOrder.Weekend or AOrder.Express;
  Result := OrderReady and PapersReady and DayAllowed;
end;
```

## case-with-too-few-branches

case has fewer than N branches -- an if is clearer

A case announces a choice of many. For one value and the rest, an if is shorter and says exactly that.

Default: OFF, hint.

**Wrong**

```pascal
type
  TColorMode = (cmLight, cmDark);

procedure PrintMode(AMode: TColorMode);
begin
  case AMode of
    cmDark: Writeln('dark');
  else
    Writeln('light');
  end;
end;
```

**Right**

```pascal
type
  TColorMode = (cmLight, cmDark);

procedure PrintMode(AMode: TColorMode);
begin
  if AMode = cmDark then
    Writeln('dark')
  else
    Writeln('light');
end;
```

## class-too-large

A class whose method implementations add up to more than 1500 lines (threshold class-too-large): the sum over every Class.Method of the unit, nested classes counted under their own path; short Get\*/Set\* accessors (at most 6 lines) are not counted, and a class whose methods are 90 % or more such accessors (class-too-large.accessor-pct) is a generated data class and is skipped. Records, helpers, interfaces and object types are not classes here. Split the class

A class that loads, checks, prints and mails has four reasons to change, and nobody can keep all of it in mind. The default limit is 1500 lines of method bodies; the example sets it to 12. Checked with this lint configuration: `{"thresholds": {"class-too-large": 12}}`.

Default: ON, info.

**Wrong**

```pascal
type
  TOrderManager = class
  public
    procedure Load;
    procedure Print;
    procedure Mail;
  end;

procedure TOrderManager.Load;
begin
  Writeln('open the file');
  Writeln('read the orders');
end;

procedure TOrderManager.Print;
begin
  Writeln('choose the printer');
  Writeln('print the invoice');
end;

procedure TOrderManager.Mail;
begin
  Writeln('connect to the server');
  Writeln('send the invoice');
end;
```

**Right**

```pascal
type
  TOrderStore = class
  public
    procedure Load;
  end;

  TOrderPrinter = class
  public
    procedure Print;
  end;

  TOrderMailer = class
  public
    procedure Mail;
  end;

procedure TOrderStore.Load;
begin
  Writeln('open the file');
  Writeln('read the orders');
end;

procedure TOrderPrinter.Print;
begin
  Writeln('choose the printer');
  Writeln('print the invoice');
end;

procedure TOrderMailer.Mail;
begin
  Writeln('connect to the server');
  Writeln('send the invoice');
end;
```

## cognitive-complexity

Cognitive complexity is too high (nesting-weighted)

Each level of nesting is one more thing to keep in mind. The code below is short, but the third level already needs a second look; real routines go on like this for a page. Leave early, and the main path stays at the left edge. Checked with this lint configuration: `{"thresholds": {"cognitive-complexity": 5}}`.

Default: ON, info. The code uses `System.Classes`.

**Wrong**

```pascal
procedure PrintLongNames(ANames: TStrings);
const
  Limit = 20;
var
  Name: string;
begin
  if ANames <> nil then
    for Name in ANames do
      if Name <> '' then
      begin
        if Length(Name) > Limit then
          Writeln(Name)
        else
          Writeln('.');
      end;
end;
```

**Right**

```pascal
procedure PrintName(const AName: string);
const
  Limit = 20;
begin
  if Length(AName) > Limit then
    Writeln(AName)
  else
    Writeln('.');
end;

procedure PrintLongNames(ANames: TStrings);
var
  Name: string;
begin
  if ANames = nil then
    Exit;
  for Name in ANames do
    if Name <> '' then
      PrintName(Name);
end;
```

**Delphi 5**

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.

## cyclomatic-complexity

Cyclomatic complexity is too high

Every if is one more path that needs a test. The example shows a small one; from thirty paths on nobody tests them all. A table has one path. A case or an if / else if chain whose arms hold one statement each counts once (2.18); the separate ifs below count one by one. Checked with this lint configuration: `{"thresholds": {"cyclomatic-complexity": 6}}`.

Default: ON, info.

**Wrong**

```pascal
type
  TWeekDay = 1..7;

function DayName(ADay: TWeekDay): string;
begin
  Result := '';
  if ADay = 1 then
    Result := 'Monday';
  if ADay = 2 then
    Result := 'Tuesday';
  if ADay = 3 then
    Result := 'Wednesday';
  if ADay = 4 then
    Result := 'Thursday';
  if ADay = 5 then
    Result := 'Friday';
  if ADay = 6 then
    Result := 'Saturday';
  if ADay = 7 then
    Result := 'Sunday';
end;
```

**Right**

```pascal
type
  TWeekDay = 1..7;

function DayName(ADay: TWeekDay): string;
const
  Names: array[TWeekDay] of string = ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday');
begin
  Result := Names[ADay];
end;
```

## deep-nesting

Nesting is too deep

At the sixth level nobody remembers what the first one asked. Leave early and give the inner loop a name of its own, and the work stands at the left.

Default: OFF, info.

**Wrong**

```pascal
procedure CopyWords(AActive: Boolean);
var
  Line: string;
  I: Integer;
begin
  if AActive then
    while not Eof do
    begin
      Readln(Line);
      if Line <> '' then
        for I := 1 to Length(Line) do
          if Line[I] > ' ' then
          begin
            Write(Line[I]);
            if Line[I] = ';' then
              Writeln;
          end;
    end;
end;
```

**Right**

```pascal
procedure WriteLine(const ALine: string);
var
  Letter: Char;
begin
  for Letter in ALine do
    if Letter > ' ' then
    begin
      Write(Letter);
      if Letter = ';' then
        Writeln;
    end;
end;

procedure CopyWords(AActive: Boolean);
var
  Line: string;
begin
  if not AActive then
    Exit;
  while not Eof do
  begin
    Readln(Line);
    WriteLine(Line);
  end;
end;
```

**Delphi 5**

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.

## duplicate-code

Duplicated code block detected (Type-2, renamed-identifier tolerant)

An error in the calculation is corrected in one place and stays in the other. The example shows a small copy; the rule reports only longer ones. One routine with a parameter does both. Checked with this lint configuration: `{"thresholds": {"duplicate-code": 40}}`.

Default: ON, info.

**Wrong**

```pascal
procedure PrintStock(ACount, ASize: Integer);
var
  Boxes, Rest: Integer;
begin
  Boxes := ACount div ASize;
  Rest := ACount mod ASize;
  if Rest > 0 then
    Boxes := Boxes + 1;
  Writeln('Boxes: ', Boxes);
  Writeln('Last box: ', Rest);
end;

procedure PrintOrder(ACount, ASize: Integer);
var
  Boxes, Rest: Integer;
begin
  Boxes := ACount div ASize;
  Rest := ACount mod ASize;
  if Rest > 0 then
    Boxes := Boxes + 1;
  Writeln('Boxes: ', Boxes);
  Writeln('Last box: ', Rest);
end;
```

**Right**

```pascal
procedure PrintBoxes(ACount, ASize: Integer);
var
  Boxes, Rest: Integer;
begin
  Boxes := ACount div ASize;
  Rest := ACount mod ASize;
  if Rest > 0 then
    Boxes := Boxes + 1;
  Writeln('Boxes: ', Boxes);
  Writeln('Last box: ', Rest);
end;
```

## inline-on-large-routine

inline on a long or try-containing routine -- the compiler will not inline it or code bloat outweighs the gain

The compiler does not expand a routine with a try block. The directive promises a speed-up that never happens.

Default: ON, hint.

**Wrong**

```pascal
function Sum(ACount: Integer): Integer; inline;
var
  I: Integer;
begin
  Result := 0;
  try
    for I := 1 to ACount do
      Inc(Result, I);
  finally
    Writeln(Result);
  end;
end;
```

**Right**

```pascal
function Sum(ACount: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  try
    for I := 1 to ACount do
      Inc(Result, I);
  finally
    Writeln(Result);
  end;
end;
```

## large-stack-local

Local variable is very large -- it can overflow the thread stack; allocate it on the heap

A thread stack is small, 1 MB by default. A large local array overflows it, at once or only when the routine is called deeper.

Default: ON, info.

**Wrong**

```pascal
function Checksum: Integer;
var
  Buffer: array[0..2000000] of Byte;
  Value: Byte;
begin
  FillChar(Buffer, SizeOf(Buffer), 0);
  Result := 0;
  for Value in Buffer do
    Inc(Result, Value);
end;
```

**Right**

```pascal
const
  BUFFER_SIZE = 2_000_000;

function Checksum: Integer;
var
  Buffer: TArray<Byte>;
  Value: Byte;
begin
  SetLength(Buffer, BUFFER_SIZE);
  Result := 0;
  for Value in Buffer do
    Inc(Result, Value);
end;
```

**Delphi 5**

Delphi 5 has no for..in and no TArray; declare a named dynamic array type and use an index loop.

## method-too-long

Routine body is too long

A routine that does not fit on the screen is read in pieces. Variables set at the top are forgotten at the bottom, and parts cannot be tested alone. The default limit is much higher; the example sets it to 5 lines. Checked with this lint configuration: `{"thresholds": {"method-too-long": 5}}`.

Default: ON, info.

**Wrong**

```pascal
procedure ShowOrder;
begin
  Writeln('Order');
  Writeln('Customer');
  Writeln('Lines');
  Writeln('Total');
  Writeln('Thank you');
end;
```

**Right**

```pascal
procedure ShowHead;
begin
  Writeln('Order');
  Writeln('Customer');
end;

procedure ShowOrder;
begin
  ShowHead;
  Writeln('Total');
end;
```

## missing-begin-update

Items are added to a visual list in a loop without BeginUpdate; wrap the loop in BeginUpdate / try..finally EndUpdate to avoid a repaint per item.

The list repaints after every item. With a few thousand items the window flickers and the loop takes many times longer.

Default: OFF, hint. The code uses `System.SysUtils, Vcl.StdCtrls`.

**Wrong**

```pascal
procedure Fill(AList: TListBox);
var
  I: Integer;
begin
  for I := 1 to 1000 do
    AList.Items.Add(IntToStr(I));
end;
```

**Right**

```pascal
procedure Fill(AList: TListBox);
var
  I: Integer;
begin
  AList.Items.BeginUpdate;
  try
    for I := 1 to 1000 do
      AList.Items.Add(IntToStr(I));
  finally
    AList.Items.EndUpdate;
  end;
end;
```

## nested-try-depth

A try statement nested more than three deep inside other try statements: the 4th level reports (deeper ones do not repeat). Move the inner levels into their own routines

Four try levels in one routine make it unclear which handler gets which exception and in which order the blocks run.

Default: ON, hint. The code uses `System.Classes, System.SysUtils`.

**Wrong**

```pascal
procedure CopyData;
var
  A, B, C: TStringList;
begin
  A := TStringList.Create;
  try
    B := TStringList.Create;
    try
      C := TStringList.Create;
      try
        try
          A.Add('x');
          B.Assign(A);
          C.Assign(B);
        except
          on E: EListError do
          begin
            Writeln(E.Message);
            raise;
          end;
        end;
      finally
        C.Free;
      end;
    finally
      B.Free;
    end;
  finally
    A.Free;
  end;
end;
```

**Right**

```pascal
procedure FillLists(ASource, ATarget, ACopy: TStrings);
begin
  ASource.Add('x');
  ATarget.Assign(ASource);
  ACopy.Assign(ATarget);
end;

procedure CopyData;
var
  A, B, C: TStringList;
begin
  B := nil;
  C := nil;
  A := TStringList.Create;
  try
    B := TStringList.Create;
    C := TStringList.Create;
    FillLists(A, B, C);
  finally
    C.Free;
    B.Free;
    A.Free;
  end;
end;
```

## nested-try-except

try..except nested directly in the try body or the except handler of another try..except (Sonar S1141) -- move the inner one into its own routine so each routine handles one failure path. OFF by default: mostly style.

Two levels of handlers make it hard to see which one catches what. A routine of its own gives the inner case a name.

Default: OFF, info. The code uses `System.SysUtils`.

**Wrong**

```pascal
function ReadNumber(const AText, AFallback: string): Integer;
begin
  try
    Result := StrToInt(AText);
  except
    on EConvertError do
      try
        Result := StrToInt(AFallback);
      except
        on EConvertError do
          Result := 0;
      end;
  end;
end;
```

**Right**

```pascal
function ReadNumber(const AText, AFallback: string): Integer;
begin
  if not TryStrToInt(AText, Result) then
    Result := StrToIntDef(AFallback, 0);
end;
```

**Delphi 5**

The TryStrTo functions came with Delphi 6. In Delphi 5 use StrToIntDef with a value that cannot occur, or Val, which returns an error position.

## routine-nesting-depth

A routine nested inside more than max\_depth (2) routines, or a routine that directly nests more than max\_nested (6) routines. Anonymous methods and forward declarations are not counted. Move the helpers out

Routines inside routines inside routines share variables across several levels. They are hard to read and impossible to test alone.

Default: ON, info.

**Wrong**

```pascal
procedure PrintReport(ARows: Integer);

  procedure PrintPage;

    procedure PrintBlock;

      procedure PrintRow;
      begin
        Writeln(ARows);
      end;

    begin
      PrintRow;
    end;

  begin
    PrintBlock;
  end;

begin
  PrintPage;
end;
```

**Right**

```pascal
procedure PrintRow(ARow: Integer);
begin
  Writeln(ARow);
end;

procedure PrintReport(ARows: Integer);
var
  Row: Integer;
begin
  for Row := 1 to ARows do
    PrintRow(Row);
end;
```

## setlength-in-loop

SetLength(A, Length(A) + 1) in a loop reallocates and copies the array on every iteration; size it once up front or grow it in larger steps.

Every SetLength by one element may move the whole array. For long arrays the time grows with the square of the length.

Default: ON, warning.

**Wrong**

```pascal
function Squares(ACount: Integer): TArray<Integer>;
var
  I: Integer;
begin
  Result := nil;
  for I := 1 to ACount do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := I * I;
  end;
end;
```

**Right**

```pascal
function Squares(ACount: Integer): TArray<Integer>;
var
  I: Integer;
begin
  SetLength(Result, ACount);
  for I := 1 to ACount do
    Result[I - 1] := I * I;
end;
```

**Delphi 5**

Delphi 5 has no TArray<T> (Delphi 2009); declare `TIntegerArray = array of Integer`.

## too-many-exit-points

Routine has too many Exit statements

With many exits it is hard to see which conditions lead where, and a clean-up step added at the end is easily skipped.

Default: ON, info.

**Wrong**

```pascal
function Problem(const AName, AStreet, ACity, AZip, ACountry: string): string;
begin
  if AName = '' then Exit('name');
  if AStreet = '' then Exit('street');
  if ACity = '' then Exit('city');
  if AZip = '' then Exit('zip');
  if ACountry = '' then Exit('country');
  if AName = ACity then Exit('same');
  Result := '';
end;
```

**Right**

```pascal
function Problem(const AName, AStreet, ACity, AZip, ACountry: string): string;
begin
  Result := '';
  if AName = '' then
    Result := 'name'
  else if AStreet = '' then
    Result := 'street'
  else if ACity = '' then
    Result := 'city'
  else if AZip = '' then
    Result := 'zip'
  else if ACountry = '' then
    Result := 'country'
  else if AName = ACity then
    Result := 'same';
end;
```

**Delphi 5**

`Exit(Value)` came with Delphi 2009; in Delphi 5 assign Result and call Exit.

## too-many-locals

Routine has too many local variables

A routine with dozens of local variables does many things at once. Grouping them into a record or splitting the routine makes each part readable.

Default: OFF, info.

**Wrong**

```pascal
procedure PrintTotals;
var
  Q01, Q02, Q03, Q04, Q05, Q06, Q07, Q08, Q09, Q10, Q11, Q12, Q13: Integer;
  P01, P02, P03, P04, P05, P06, P07, P08, P09, P10, P11, P12, P13: Integer;
begin
  Q01 := 1; Q02 := 2; Q03 := 3; Q04 := 4; Q05 := 5; Q06 := 6; Q07 := 7;
  Q08 := 8; Q09 := 9; Q10 := 10; Q11 := 11; Q12 := 12; Q13 := 13;
  P01 := Q01; P02 := Q02; P03 := Q03; P04 := Q04; P05 := Q05; P06 := Q06; P07 := Q07;
  P08 := Q08; P09 := Q09; P10 := Q10; P11 := Q11; P12 := Q12; P13 := Q13;
  Writeln(P01 + P02 + P03 + P04 + P05 + P06 + P07 + P08 + P09 + P10 + P11 + P12 + P13);
end;
```

**Right**

```pascal
type
  TMonthValues = array[1..13] of Integer;

procedure PrintTotals;
var
  Quantities: TMonthValues;
  I, Total: Integer;
begin
  Total := 0;
  for I := Low(Quantities) to High(Quantities) do
  begin
    Quantities[I] := I;
    Inc(Total, Quantities[I]);
  end;
  Writeln(Total);
end;
```

## too-many-parameters

Routine has too many parameters

A call with many arguments is easy to get wrong, above all when neighbours have the same type. A record names each value.

Default: OFF, info.

**Wrong**

```pascal
procedure PrintLabel(const AName, AStreet, ACity, AZip, ACountry, APhone, AMail, ANote: string);
begin
  Writeln(AName, AStreet, ACity, AZip, ACountry, APhone, AMail, ANote);
end;
```

**Right**

```pascal
type
  TContact = record
    Name, Street, City, Zip, Country, Phone, Mail, Note: string;
  end;

procedure PrintLabel(const AContact: TContact);
begin
  Writeln(AContact.Name, AContact.Street, AContact.City, AContact.Zip, AContact.Country,
    AContact.Phone, AContact.Mail, AContact.Note);
end;
```

## unit-too-large

Unit exceeds N source lines

The page sets the limit to 18 lines to show it; the normal limit is 2000. Nobody finds his way in a unit that long, and two people always change it at the same time. Checked with this lint configuration: `{"thresholds": {"unit-too-large": 18}}`.

Default: ON, info.

**Wrong**

```pascal
unit Shop.Prices;

interface

function NetTotal(ACount: Integer): Integer;
function GrossTotal(ACount: Integer): Integer;

implementation

function NetTotal(ACount: Integer): Integer;
begin
  Result := ACount * 10;
end;

function GrossTotal(ACount: Integer): Integer;
begin
  Result := ACount * 12;
end;

end.
```

**Right**

```pascal
unit Shop.NetPrices;

interface

function NetTotal(ACount: Integer): Integer;

implementation

function NetTotal(ACount: Integer): Integer;
begin
  Result := ACount * 10;
end;

end.
```

```pascal
unit Shop.GrossPrices;

interface

function GrossTotal(ACount: Integer): Integer;

implementation

function GrossTotal(ACount: Integer): Integer;
begin
  Result := ACount * 12;
end;

end.
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
