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

Default: ON, hint.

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

A class that loads, checks, prints and mails has four reasons to change, and nobody can keep all of it in mind. Think of 1500 lines behind these headings: each group is a class of its own.

Default: ON, info.

**Wrong**

```pascal
type
  TOrderManager = class
  public
    procedure LoadFromFile(const AFileName: string);
    procedure SaveToFile(const AFileName: string);
    procedure CheckPrices;
    procedure CheckStock;
    procedure PrintInvoice;
    procedure PrintDeliveryNote;
  end;
```

**Right**

```pascal
type
  TOrderStorage = class
  public
    procedure LoadFromFile(const AFileName: string);
    procedure SaveToFile(const AFileName: string);
  end;

  TOrderCheck = class
  public
    procedure CheckPrices;
    procedure CheckStock;
  end;

  TOrderPapers = class
  public
    procedure PrintInvoice;
    procedure PrintDeliveryNote;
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

## cyclomatic-complexity

Cyclomatic complexity is too high

Every if is one more path that needs a test. The example shows a small one; from thirty paths on nobody tests them all. A table has one path. Checked with this lint configuration: `{"thresholds": {"cyclomatic-complexity": 6}}`.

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

Default: ON, info.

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

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
