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

## redundant-begin-end

begin..end around a single statement; the brackets can be removed.

The brackets around a single statement add two lines and no meaning.

Default: ON, hint.

**Wrong**

```pascal
procedure Count(AValue: Integer; var APositive: Integer);
begin
  if AValue > 0 then
  begin
    Inc(APositive);
  end;
end;
```

**Right**

```pascal
procedure Count(AValue: Integer; var APositive: Integer);
begin
  if AValue > 0 then
    Inc(APositive);
end;
```

## redundant-field-init

Constructor sets a field to the value a new object already has

A new object starts with all fields zero, nil or empty. Setting them again is noise that hides the values that do matter.

Default: ON, hint.

**Wrong**

```pascal
type
  TCounter = class
  private
    FCount: Integer;
    FStep: Integer;
  public
    constructor Create;
    function Next: Integer;
  end;

constructor TCounter.Create;
begin
  inherited Create;
  FCount := 0;
  FStep := 5;
end;

function TCounter.Next: Integer;
begin
  Inc(FCount, FStep);
  Result := FCount;
end;
```

**Right**

```pascal
type
  TCounter = class
  private
    FCount: Integer;
    FStep: Integer;
  public
    constructor Create;
    function Next: Integer;
  end;

constructor TCounter.Create;
begin
  inherited Create;
  FStep := 5;
end;

function TCounter.Next: Integer;
begin
  Inc(FCount, FStep);
  Result := FCount;
end;
```

## regex-created-in-loop

A TRegEx created inside a loop from a pattern the loop does not change, by TRegEx.Create or by a static TRegEx.IsMatch / Match / Matches / Replace / Split: the pattern is compiled again on every pass. Create it once before the loop

The pattern is compiled again on every pass. On a long list most of the time goes into compiling, not into matching.

Default: ON, hint. The code uses `System.RegularExpressions`.

**Wrong**

```pascal
function CountNumbers(const ALines: array of string): Integer;
var
  Line: string;
begin
  Result := 0;
  for Line in ALines do
    if TRegEx.IsMatch(Line, '^\d+$') then
      Inc(Result);
end;
```

**Right**

```pascal
function CountNumbers(const ALines: array of string): Integer;
var
  Line: string;
  Number: TRegEx;
begin
  Result := 0;
  Number := TRegEx.Create('^\d+$');
  for Line in ALines do
    if Number.IsMatch(Line) then
      Inc(Result);
end;
```

**Delphi 5**

Delphi 5 has no TRegEx (Delphi XE brought it); with a library such as TRegExpr the same applies.

## repeated-type-switch

Same case-selector repeated across 3+ methods -- Replace Conditional with Polymorphism (project-wide)

The same case over the same type stands in several methods. A new kind has to be added in each, and one is easily forgotten.

Default: OFF, info.

**Wrong**

```pascal
type
  TKind = (skCircle, skSquare);

  TShape = class
    Kind: TKind;
    function Name: string;
    function Corners: Integer;
    function Code: Char;
  end;

function TShape.Name: string;
begin
  case Kind of
    skCircle: Result := 'circle';
    skSquare: Result := 'square';
  else
    Result := '';
  end;
end;

function TShape.Corners: Integer;
begin
  case Kind of
    skCircle: Result := 0;
    skSquare: Result := 4;
  else
    Result := -1;
  end;
end;

function TShape.Code: Char;
begin
  case Kind of
    skCircle: Result := 'C';
    skSquare: Result := 'S';
  else
    Result := '?';
  end;
end;
```

**Right**

```pascal
type
  TShape = class
    function Name: string; virtual; abstract;
    function Corners: Integer; virtual; abstract;
  end;

  TCircle = class(TShape)
    function Name: string; override;
    function Corners: Integer; override;
  end;

function TCircle.Name: string;
begin
  Result := 'circle';
end;

function TCircle.Corners: Integer;
begin
  Result := 0;
end;
```

## replace-temp-with-query

A local of a method written once, unconditionally, from a computation over fields / properties / constants only (no local, parameter, Result or call with arguments, nothing in it written in the routine) and then only read: replace the temp with a parameterless query method. OFF by default

A value computed from the fields into a local can only be used in that method. A query method gives it a name that others can use.

Default: OFF, hint.

**Wrong**

```pascal
type
  TOrder = class
  private
    FQuantity: Integer;
    FPrice: Integer;
  public
    constructor Create(AQuantity, APrice: Integer);
    function Due: Integer;
  end;

constructor TOrder.Create(AQuantity, APrice: Integer);
begin
  inherited Create;
  FQuantity := AQuantity;
  FPrice := APrice;
end;

function TOrder.Due: Integer;
var
  Total: Integer;
begin
  Total := FQuantity * FPrice;
  Result := Total;
  if Total > 100 then
    Result := Total - 5;
end;
```

**Right**

```pascal
type
  TOrder = class
  private
    FQuantity: Integer;
    FPrice: Integer;
    function Total: Integer;
  public
    constructor Create(AQuantity, APrice: Integer);
    function Due: Integer;
  end;

constructor TOrder.Create(AQuantity, APrice: Integer);
begin
  inherited Create;
  FQuantity := AQuantity;
  FPrice := APrice;
end;

function TOrder.Total: Integer;
begin
  Result := FQuantity * FPrice;
end;

function TOrder.Due: Integer;
begin
  Result := Total;
  if Total > 100 then
    Result := Total - 5;
end;
```

## separate-query-from-modifier

Value-returning function also mutates state -- Command-Query Separation violation; split into a pure query and a command

A function that also changes something cannot be called just to ask. Calling it twice gives two answers.

Default: OFF, info.

**Wrong**

```pascal
type
  TCounter = class
  private
    FCount: Integer;
  public
    function BumpAndGet: Integer;
  end;

function TCounter.BumpAndGet: Integer;
begin
  FCount := FCount + 1;
  Result := FCount;
end;
```

**Right**

```pascal
type
  TCounter = class
  private
    FCount: Integer;
  public
    procedure Bump;
    function Current: Integer;
  end;

procedure TCounter.Bump;
begin
  FCount := FCount + 1;
end;

function TCounter.Current: Integer;
begin
  Result := FCount;
end;
```

## split-variable

Local reused for two unrelated purposes (disjoint lifetimes) -- Split Variable into two locals

One variable for two purposes makes the reader follow its value through the routine. Two names say what each one holds.

Default: OFF, info.

**Wrong**

```pascal
procedure Report(AWidth, AHeight: Integer);
var
  Temp: Integer;
begin
  Temp := AWidth * AHeight;
  Writeln(Temp);
  Temp := 2 * (AWidth + AHeight);
  Writeln(Temp);
end;
```

**Right**

```pascal
procedure Report(AWidth, AHeight: Integer);
var
  Area, Perimeter: Integer;
begin
  Area := AWidth * AHeight;
  Writeln(Area);
  Perimeter := 2 * (AWidth + AHeight);
  Writeln(Perimeter);
end;
```

## string-if-chain

An if/else-if chain compares the same string against four or more literals; a lookup (TDictionary, IndexText + case) reads and extends better.

A long chain of comparisons with the same string is hard to scan and every new value makes it longer.

Default: ON, hint.

**Wrong**

```pascal
function ExitCode(const ACommand: string): Integer;
begin
  if ACommand = 'open' then
    Result := 1
  else if ACommand = 'save' then
    Result := 2
  else if ACommand = 'print' then
    Result := 3
  else if ACommand = 'close' then
    Result := 4
  else
    Result := 0;
end;
```

**Right**

```pascal
function ExitCode(const ACommand: string): Integer;
const
  COMMANDS: array[0..3] of string = ('open', 'save', 'print', 'close');
var
  I: Integer;
begin
  Result := 0;
  for I := Low(COMMANDS) to High(COMMANDS) do
    if ACommand = COMMANDS[I] then
      Exit(I + 1);
end;
```

**Delphi 5**

`Exit(Value)` came with Delphi 2009; in Delphi 5 assign Result and call Exit.

## suboptimal-math

Power(X, 2), Power(X, 0.5) and Sqrt(Sqr(A)+Sqr(B)) have dedicated cheaper and more accurate functions: Sqr, Sqrt, Hypot.

Power computes through a logarithm. Sqr is exact, faster and says what is meant.

Default: ON, hint. The code uses `System.Math`.

**Wrong**

```pascal
function Area(ARadius: Double): Double;
begin
  Result := Pi * Power(ARadius, 2);
end;
```

**Right**

```pascal
function Area(ARadius: Double): Double;
begin
  Result := Pi * Sqr(ARadius);
end;
```

## too-many-bool-fields

Class has many Boolean fields -- they are probably a state machine or a set of flags in disguise

Many flags allow combinations that must never happen. A set or a state type names the valid ones.

Default: OFF, info.

**Wrong**

```pascal
type
  TOrder = class
    IsNew, IsOpen, IsPaid, IsPacked, IsShipped, IsClosed: Boolean;
  end;
```

**Right**

```pascal
type
  TOrderState = (osNew, osOpen, osPaid, osPacked, osShipped, osClosed);

  TOrder = class
    State: TOrderState;
  end;
```

## trivial-accessor

Accessor method only reads or writes a field

A getter that only returns the field adds code without adding behaviour. The property can read the field directly.

Default: ON, hint.

**Wrong**

```pascal
type
  TItem = class
  private
    FName: string;
    function GetName: string;
  public
    property Name: string read GetName write FName;
  end;

function TItem.GetName: string;
begin
  Result := FName;
end;
```

**Right**

```pascal
type
  TItem = class
  private
    FName: string;
  public
    property Name: string read FName write FName;
  end;
```

## use-last-element

L\[L.Count - 1] reads the last element; write L.Last.

Last says what is meant and cannot be off by one.

Default: ON, hint. The code uses `System.Classes`.

**Wrong**

```pascal
function Newest(AItems: TList): Pointer;
begin
  Result := AItems[AItems.Count - 1];
end;
```

**Right**

```pascal
function Newest(AItems: TList): Pointer;
begin
  Result := AItems.Last;
end;
```

## used-as-enum

A variable, parameter, field, property or dataset field that the unit only compares with, tests with `in`, case's over or assigns a closed set of 2-10 code literals (short strings / characters, or byte-sized integers; an integer needs a case or three values): make it an enum (a column: D\_BYTETAG). Any other compare, an ordering compare or a range taints it. Project view: repo enum-candidates. OFF by default

A variable that only holds a fixed set of codes is an enumeration. The type lets the compiler check the values.

Default: OFF, hint.

**Wrong**

```pascal
procedure Show(AState: Integer);
begin
  if AState = 1 then
    Writeln('new')
  else if AState = 2 then
    Writeln('open')
  else if AState = 3 then
    Writeln('closed');
end;
```

**Right**

```pascal
type
  TState = (stNew, stOpen, stClosed);

procedure Show(AState: TState);
const
  NAMES: array[TState] of string = ('new', 'open', 'closed');
begin
  Writeln(NAMES[AState]);
end;
```

## value-param-assigned

By-value parameter used as a local variable

A changed parameter no longer holds what the caller passed. A local variable keeps both values clear.

Default: OFF, hint.

**Wrong**

```pascal
function Digits(AValue: Integer): Integer;
begin
  Result := 0;
  while AValue > 0 do
  begin
    AValue := AValue div 10;
    Inc(Result);
  end;
end;
```

**Right**

```pascal
function Digits(AValue: Integer): Integer;
var
  Rest: Integer;
begin
  Result := 0;
  Rest := AValue;
  while Rest > 0 do
  begin
    Rest := Rest div 10;
    Inc(Result);
  end;
end;
```

## var-param-never-written

var parameter that is never written

A var parameter says that the routine changes the value. When it never does, the reader and the caller are misled.

Default: ON, hint.

**Wrong**

```pascal
procedure Show(var ACount: Integer);
begin
  Writeln(ACount);
end;
```

**Right**

```pascal
procedure Show(ACount: Integer);
begin
  Writeln(ACount);
end;
```

## variant-in-loop

Arithmetic on a Variant inside a loop (late-bound calls)

Every operation on a Variant finds out the type at run time. In a loop that costs much more than the arithmetic itself.

Default: ON, hint.

**Wrong**

```pascal
function SumUp(ACount: Integer): Integer;
var
  Total: Variant;
  I: Integer;
begin
  Total := 0;
  for I := 1 to ACount do
    Total := Total + I;
  Result := Total;
end;
```

**Right**

```pascal
function SumUp(ACount: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to ACount do
    Inc(Result, I);
end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
