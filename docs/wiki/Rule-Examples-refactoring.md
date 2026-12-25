# Rule examples: refactoring

All groups: [Rule examples](Rule-Examples).

## boolean-assign-if

if/else only assigns True and False to the same variable; assign the condition directly (V := Cond, or V := not Cond).

The condition is already the value. Four lines and two assignments say what one assignment says, and the branches can be exchanged by mistake.

Default: ON, info. The code uses `Vcl.StdCtrls`.

**Wrong**

```pascal
procedure ShowState(ADelete: TButton; ACount: Integer);
begin
  if ACount > 0 then
    ADelete.Enabled := True
  else
    ADelete.Enabled := False;
end;
```

**Right**

```pascal
procedure ShowState(ADelete: TButton; ACount: Integer);
begin
  ADelete.Enabled := ACount > 0;
end;
```

## boolean-flag-parameter

Boolean flag parameter selects behavior -- consider splitting the routine

PrintOrder(7, True) - what is True? The caller has to look it up, and inside there are two routines in one. Two names say it.

Default: OFF, hint.

**Wrong**

```pascal
procedure PrintOrder(ANumber: Integer; ADraft: Boolean);
begin
  if ADraft then
    Writeln('Draft of order ', ANumber)
  else
    Writeln('Order ', ANumber);
end;
```

**Right**

```pascal
procedure PrintOrder(ANumber: Integer);
begin
  Writeln('Order ', ANumber);
end;

procedure PrintDraft(ANumber: Integer);
begin
  Writeln('Draft of order ', ANumber);
end;
```

## collapsible-if

Nested if without else can be collapsed into one condition: if A and B then ...

Two ifs, one question. One condition is shorter and takes away a level of indentation.

Default: ON, hint. The code uses `System.Classes`.

**Wrong**

```pascal
procedure AddName(ANames: TStrings; const AName: string);
begin
  if AName <> '' then
    if ANames.IndexOf(AName) < 0 then
      ANames.Add(AName);
end;
```

**Right**

```pascal
procedure AddName(ANames: TStrings; const AName: string);
begin
  if (AName <> '') and (ANames.IndexOf(AName) < 0) then
    ANames.Add(AName);
end;
```

## const-group-enum

An integer type alias (TLevel = type SmallInt) with a gapless family of 3 or more integer consts in the same unit (typed X: TLevel = 2, or named TLevel\_X = SmallInt(2)): an enum in disguise. OFF by default

A level can hold 17 here, and the compiler does not mind. An enumeration allows only the values that exist, and a case statement can be checked.

Default: OFF, hint.

**Wrong**

```pascal
type
  TLevel = type SmallInt;

const
  LevelLow: TLevel = 0;
  LevelMiddle: TLevel = 1;
  LevelHigh: TLevel = 2;

function IsUrgent(ALevel: TLevel): Boolean;
begin
  Result := ALevel = LevelHigh;
end;
```

**Right**

```pascal
type
  TLevel = (lvLow, lvMiddle, lvHigh);

function IsUrgent(ALevel: TLevel): Boolean;
begin
  Result := ALevel = lvHigh;
end;
```

## contains-before-remove

if D.ContainsKey(K) then D.Remove(K): TDictionary.Remove is already a no-op for a missing key, so the test only costs a second lookup. Call D.Remove(K) directly.

Remove does nothing when the key is missing, so the question is not needed. It only searches the dictionary twice.

Default: OFF, hint. The code uses `System.Generics.Collections`.

**Wrong**

```pascal
procedure Forget(APrices: TDictionary<string, Integer>; const AArticle: string);
begin
  if APrices.ContainsKey(AArticle) then
    APrices.Remove(AArticle);
end;
```

**Right**

```pascal
procedure Forget(APrices: TDictionary<string, Integer>; const AArticle: string);
begin
  APrices.Remove(AArticle);
end;
```

## derived-variable

A field that the methods of its class assign at two or more places, always with the same expression over other fields of the class (a constructor or destructor zeroing it does not count): replace the derived variable with a query. OFF by default

The total has to be calculated again at every place that changes a part of it. The third place will forget it. A function is always right.

Default: OFF, hint.

**Wrong**

```pascal
type
  TOrderLine = class
  strict private
    FCount: Integer;
    FPrice: Integer;
    FTotal: Integer;
  public
    procedure SetCount(AValue: Integer);
    procedure SetPrice(AValue: Integer);
    property Total: Integer read FTotal;
  end;

procedure TOrderLine.SetCount(AValue: Integer);
begin
  FCount := AValue;
  FTotal := FCount * FPrice;
end;

procedure TOrderLine.SetPrice(AValue: Integer);
begin
  FPrice := AValue;
  FTotal := FCount * FPrice;
end;
```

**Right**

```pascal
type
  TOrderLine = class
  strict private
    FCount: Integer;
    FPrice: Integer;
  public
    function Total: Integer;
    property Count: Integer read FCount write FCount;
    property Price: Integer read FPrice write FPrice;
  end;

function TOrderLine.Total: Integer;
begin
  Result := FCount * FPrice;
end;
```

## double-dictionary-lookup

ContainsKey followed by an indexed read looks the key up twice -- use TryGetValue

The dictionary is searched twice for the same key. In a loop over many rows that is half of the time. TryGetValue asks and reads in one step.

Default: ON, info. The code uses `System.Generics.Collections`.

**Wrong**

```pascal
function PriceOf(APrices: TDictionary<string, Integer>; const AArticle: string): Integer;
begin
  Result := 0;
  if APrices.ContainsKey(AArticle) then
    Result := APrices[AArticle];
end;
```

**Right**

```pascal
function PriceOf(APrices: TDictionary<string, Integer>; const AArticle: string): Integer;
begin
  if not APrices.TryGetValue(AArticle, Result) then
    Result := 0;
end;
```

## else-after-exit

else after a branch that ends in Exit/raise/Continue/Break -- drop the else to cut nesting (on an else-if chain arm only when every earlier arm leaves too)

After Exit the else is not needed. Without it the main path stands at the left, and the special case is done with in two lines.

Default: OFF, hint.

**Wrong**

```pascal
procedure PrintTotal(ACount, ASum: Integer);
begin
  if ACount = 0 then
    Exit
  else
  begin
    Writeln('Orders: ', ACount);
    Writeln('Total: ', ASum);
  end;
end;
```

**Right**

```pascal
procedure PrintTotal(ACount, ASum: Integer);
begin
  if ACount = 0 then
    Exit;
  Writeln('Orders: ', ACount);
  Writeln('Total: ', ASum);
end;
```

## extract-constant

Extract the literal at --fix-line / --col into a named constant (on demand: reports only when its fix is asked for)

The number says nothing about itself, and the next developer changes only one of the three places. A constant has a name and one place.

Default: OFF, hint.

**Wrong**

```pascal
function IsFull(ACount: Integer): Boolean;
begin
  Result := ACount >= 25;
end;
```

**Right**

```pascal
const
  MaxSeats = 25;

function IsFull(ACount: Integer): Boolean;
begin
  Result := ACount >= MaxSeats;
end;
```

## feature-envy

Method accesses another class more than its own -- Move Method closer to the data it uses

The method asks the order for everything and uses nothing of its own. It belongs into the order, where the values are.

Default: OFF, info.

**Wrong**

```pascal
type
  TOrder = class
  strict private
    FCount, FPrice, FFreight: Integer;
  public
    property Count: Integer read FCount write FCount;
    property Price: Integer read FPrice write FPrice;
    property Freight: Integer read FFreight write FFreight;
  end;

  TInvoice = class
  public
    function TotalOf(AOrder: TOrder): Integer;
  end;

function TInvoice.TotalOf(AOrder: TOrder): Integer;
begin
  Result := AOrder.Count * AOrder.Price + AOrder.Freight;
  if AOrder.Count = 0 then
    Result := AOrder.Freight;
end;
```

**Right**

```pascal
type
  TOrder = class
  strict private
    FCount, FPrice, FFreight: Integer;
  public
    function Total: Integer;
    property Count: Integer read FCount write FCount;
    property Price: Integer read FPrice write FPrice;
    property Freight: Integer read FFreight write FFreight;
  end;

  TInvoice = class
  public
    function TotalOf(AOrder: TOrder): Integer;
  end;

function TOrder.Total: Integer;
begin
  Result := FCount * FPrice + FFreight;
end;

function TInvoice.TotalOf(AOrder: TOrder): Integer;
begin
  Result := AOrder.Total;
end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
