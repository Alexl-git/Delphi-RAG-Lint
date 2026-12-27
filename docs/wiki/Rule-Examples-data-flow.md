# Rule examples: data flow

All groups: [Rule examples](Rule-Examples).

## constant-return

Function whose every assignment to Result is the same literal

Both ways give the same answer. One of them should say no; the caller believes that the empty order was saved.

Default: OFF, hint.

**Wrong**

```pascal
function SaveOrder(ALineCount: Integer): Boolean;
begin
  if ALineCount = 0 then
    Exit(True);
  Writeln('saved');
  Result := True;
end;
```

**Right**

```pascal
function SaveOrder(ALineCount: Integer): Boolean;
begin
  if ALineCount = 0 then
    Exit(False);
  Writeln('saved');
  Result := True;
end;
```

**Delphi 5**

Exit with a value came with Delphi 2009. Write `Result := False; Exit;`.

## dead-store-before-out-arg

Value overwritten by an out argument before it is read; the out mode comes from the signature, or from the receiver's static type (ref\_types) on a method

An out parameter is always written by the routine. The 5 is never seen by anybody, though the reader believes that it is the default.

Default: OFF, warning.

**Wrong**

```pascal
procedure ReadLimit(out ALimit: Integer);
begin
  ALimit := 3;
end;

function CurrentLimit: Integer;
var
  Limit: Integer;
begin
  Limit := 5;
  ReadLimit(Limit);
  Result := Limit;
end;
```

**Right**

```pascal
procedure ReadLimit(out ALimit: Integer);
begin
  ALimit := 3;
end;

function CurrentLimit: Integer;
var
  Limit: Integer;
begin
  ReadLimit(Limit);
  Result := Limit;
end;
```

## double-free

Object freed twice on a path with no reassignment between (double free)

Exit does not skip a finally block. The list is freed before Exit and a second time by the finally block. That may crash at once, or damage another object and crash much later in code that is correct.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure PrintLines(ASource: TFunc<TStringList>);
var
  Lines: TStringList;
begin
  Lines := ASource();
  try
    if Lines.Count = 0 then
    begin
      Lines.Free;
      Exit;
    end;
    Writeln(Lines.Text);
  finally
    Lines.Free;
  end;
end;
```

**Right**

```pascal
procedure PrintLines(ASource: TFunc<TStringList>);
var
  Lines: TStringList;
begin
  Lines := ASource();
  try
    if Lines.Count = 0 then
      Exit;
    Writeln(Lines.Text);
  finally
    Lines.Free;
  end;
end;
```

## function-result-not-set

Function Result not assigned on every path

On the path that sets no Result the function returns whatever was in the register, a different value on every call. Small orders would get a random discount here.

Default: ON, warning.

**Wrong**

```pascal
function DiscountFor(AQuantity: Integer): Currency;
begin
  if AQuantity >= 100 then
    Result := 0.10
  else if AQuantity >= 10 then
    Result := 0.05;
end;
```

**Right**

```pascal
function DiscountFor(AQuantity: Integer): Currency;
begin
  if AQuantity >= 100 then
    Result := 0.10
  else if AQuantity >= 10 then
    Result := 0.05
  else
    Result := 0;
end;
```

## local-only-out-arg

Local that only receives out arguments and is read nowhere; the out mode comes from the signature, or from the receiver's static type (ref\_types) on a method

The variable receives a result that nothing reads. Either the result was forgotten or the call with it is not needed.

Default: OFF, info. The code uses `System.SysUtils`.

**Wrong**

```pascal
procedure SplitName(const AFull: string; out AFirst: string; out ALast: string);
begin
  AFirst := AFull.Substring(0, 1);
  ALast := AFull.Substring(1);
end;

function FirstName(const AFull: string): string;
var
  Last: string;
begin
  SplitName(AFull, Result, Last);
end;
```

**Right**

```pascal
procedure SplitName(const AFull: string; out AFirst: string; out ALast: string);
begin
  AFirst := AFull.Substring(0, 1);
  ALast := AFull.Substring(1);
end;

function Initials(const AFull: string): string;
var
  First: string;
  Last: string;
begin
  SplitName(AFull, First, Last);
  Result := First + Last;
end;
```

## loop-var-after-loop

Loop variable used after the loop

After a for loop that ran to its end the loop variable has no defined value. When the name is not found, this function returns an index that looks valid or lies behind the list.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
function IndexOfName(ANames: TStrings; const AName: string): Integer;
var
  I: Integer;
begin
  for I := 0 to ANames.Count - 1 do
    if SameText(ANames[I], AName) then
      Break;
  Result := I;
end;
```

**Right**

```pascal
function IndexOfName(ANames: TStrings; const AName: string): Integer;
var
  I: Integer;
begin
  for I := 0 to ANames.Count - 1 do
    if SameText(ANames[I], AName) then
      Exit(I);
  Result := -1;
end;
```

**Delphi 5**

`Exit(I)` does not exist there. Set `Result := -1` before the loop, and in the loop write `begin Result := I; Exit; end`.

## managed-result-read-first

Result of a string, dynamic array, interface or Variant function read before it is set

A string Result does not start empty: the compiler passes in the variable of the caller. Called in a loop, this function returns the text of the call before with the new text behind it.

Default: ON, warning.

**Wrong**

```pascal
function StatusText(AActive, ALocked: Boolean): string;
begin
  if AActive then
    Result := Result + 'active ';
  if ALocked then
    Result := Result + 'locked ';
end;
```

**Right**

```pascal
function StatusText(AActive, ALocked: Boolean): string;
begin
  Result := '';
  if AActive then
    Result := Result + 'active ';
  if ALocked then
    Result := Result + 'locked ';
end;
```

## maybe-object-leak

Created object may leak: some path does not free it or hand it over

An empty file gives nil, and then nobody has the list any more: it stays in memory. With a file that has lines the caller gets the list and frees it, which makes the leak hard to find. The right version always hands over the list, an empty one as well.

Default: OFF, info. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
function ReadLog(const AFileName: string): TStringList;
var
  Lines: TStringList;
begin
  Result := nil;
  Lines := TStringList.Create;
  Lines.LoadFromFile(AFileName, TEncoding.UTF8);
  if Lines.Count > 0 then
    Result := Lines;
end;
```

**Right**

```pascal
function ReadLog(const AFileName: string): TStringList;
begin
  Result := TStringList.Create;
  try
    Result.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    Result.Free;
    raise;
  end;
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

## maybe-used-before-assignment

Variable may be used before assignment: some path to the use assigns it and another does not

One of the ways to the last line sets no discount. For an order below 1000 the price is then multiplied by whatever was left on the stack.

Default: OFF, warning.

**Wrong**

```pascal
function PriceOf(ATotal: Currency): Currency;
var
  Percent: Integer;
begin
  if ATotal >= 1000 then
    Percent := 10;
  Result := ATotal * (100 - Percent) / 100;
end;
```

**Right**

```pascal
function PriceOf(ATotal: Currency): Currency;
var
  Percent: Integer;
begin
  Percent := 0;
  if ATotal >= 1000 then
    Percent := 10;
  Result := ATotal * (100 - Percent) / 100;
end;
```

## not-assigned-interface

Interface variable dereferenced before assignment (nil interface call)

A local interface variable starts as nil. A call through it is an access violation, every time.

Default: OFF, warning.

**Wrong**

```pascal
type
  IGreeter = interface
    ['{6C0E1B0C-9B0F-4C39-8C1D-5B1F3B0B7A11}']
    procedure Greet(const AName: string);
  end;

procedure Welcome;
var
  AGreeter: IGreeter;
begin
  AGreeter.Greet('Anna');
end;
```

**Right**

```pascal
type
  IGreeter = interface
    ['{6C0E1B0C-9B0F-4C39-8C1D-5B1F3B0B7A11}']
    procedure Greet(const AName: string);
  end;

procedure Welcome(const AGreeter: IGreeter);
begin
  AGreeter.Greet('Anna');
end;
```

## object-leak

Created object is lost: no path frees it, stores it or hands it over

Nobody frees the list, so every call loses its memory. A program that runs for days grows until it stops.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
function CountLines(const AFileName: string): Integer;
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  Lines.LoadFromFile(AFileName, TEncoding.UTF8);
  Result := Lines.Count;
end;
```

**Right**

```pascal
function CountLines(const AFileName: string): Integer;
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(AFileName, TEncoding.UTF8);
    Result := Lines.Count;
  finally
    Lines.Free;
  end;
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

## out-param-not-set

out parameter not assigned on every path

An out parameter promises the caller a value. When the text is empty, the caller goes on with whatever its variable held.

Default: OFF, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
procedure ReadPort(const AText: string; out APort: Integer);
begin
  if AText <> '' then
    APort := StrToInt(AText);
end;
```

**Right**

```pascal
const
  DefaultPort = 8080;

procedure ReadPort(const AText: string; out APort: Integer);
begin
  APort := DefaultPort;
  if AText <> '' then
    APort := StrToInt(AText);
end;
```

## overwrite-before-read

Value overwritten before it is read

The first value is thrown away unread. Usually the second line should have used it: here the discount is lost.

Default: OFF, warning.

**Wrong**

```pascal
function PriceWithTax(APrice, ADiscount, ATaxRate: Currency): Currency;
var
  Net: Currency;
begin
  Net := APrice - ADiscount;
  Net := APrice * (1 + ATaxRate);
  Result := Net;
end;
```

**Right**

```pascal
function PriceWithTax(APrice, ADiscount, ATaxRate: Currency): Currency;
var
  Net: Currency;
begin
  Net := APrice - ADiscount;
  Result := Net * (1 + ATaxRate);
end;
```

## result-record-field-not-set

A function returns a record with a number, Boolean, enumeration, pointer or object field it did not set, and code of the project reads that field; lint-all only

The compiler warns when a function sets no field at all; one field is enough to silence it. The others keep what was on the stack: for an empty list the caller gets a number that changes from run to run.

Default: ON, warning.

**Wrong**

```pascal
type
  TAverage = record
    IsKnown: Boolean;
    Value: Double;
  end;

function AverageOf(const AValues: array of Double): TAverage;
var
  Total: Double;
  I: Integer;
begin
  Total := 0;
  for I := Low(AValues) to High(AValues) do
    Total := Total + AValues[I];
  Result.IsKnown := Length(AValues) > 0;
  if Result.IsKnown then
    Result.Value := Total / Length(AValues);
end;

function LimitOf(const AValues: array of Double): Double;
begin
  Result := AverageOf(AValues).Value * 1.5;
end;
```

**Right**

```pascal
type
  TAverage = record
    IsKnown: Boolean;
    Value: Double;
  end;

function AverageOf(const AValues: array of Double): TAverage;
var
  Total: Double;
  I: Integer;
begin
  Total := 0;
  for I := Low(AValues) to High(AValues) do
    Total := Total + AValues[I];
  Result.IsKnown := Length(AValues) > 0;
  Result.Value := 0;
  if Result.IsKnown then
    Result.Value := Total / Length(AValues);
end;

function LimitOf(const AValues: array of Double): Double;
begin
  Result := AverageOf(AValues).Value * 1.5;
end;
```

## used-before-assignment

Variable used before assignment: no path to the use assigns it; with an index (ref\_types) also a local passed by value or const to a method before it is assigned (1.52 EX1: folded in from by-value-arg-before-assignment); param case-else-assumed-exhaustive (1 = a case without else is assumed to match; default 0)

A local number is not set to 0 when the routine starts; it holds what was left on the stack. The total is right in the test and wrong at the customer.

Default: ON, error.

**Wrong**

```pascal
function TotalOf(const APrices: array of Currency): Currency;
var
  Sum: Currency;
  I: Integer;
begin
  for I := Low(APrices) to High(APrices) do
    Sum := Sum + APrices[I];
  Result := Sum;
end;
```

**Right**

```pascal
function TotalOf(const APrices: array of Currency): Currency;
var
  I: Integer;
begin
  Result := 0;
  for I := Low(APrices) to High(APrices) do
    Result := Result + APrices[I];
end;
```

## write-only-local

Local assigned but never read

A value that is computed and never used is either left over or, more often, a forgotten step. Here the folder should have been created.

Default: ON, info. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure SaveNames(ANames: TStrings; const AFileName: string);
var
  Folder: string;
begin
  Folder := ExtractFilePath(AFileName);
  ANames.SaveToFile(AFileName, TEncoding.UTF8);
end;
```

**Right**

```pascal
procedure SaveNames(ANames: TStrings; const AFileName: string);
var
  Folder: string;
begin
  Folder := ExtractFilePath(AFileName);
  if (Folder <> '') and not ForceDirectories(Folder) then
    RaiseLastOSError;
  ANames.SaveToFile(AFileName, TEncoding.UTF8);
end;
```

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows. RaiseLastOSError came with Delphi 6. In Delphi 5 the routine is RaiseLastWin32Error.

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
