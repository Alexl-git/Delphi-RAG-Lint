# Rule examples: refactoring

All groups: [Rule examples](Rule-Examples).

## boolean-assign-if

if/else only assigns True and False to the same variable; assign the condition directly (V := Cond, or V := not Cond).

The condition is already the value. Four lines and two assignments say what one assignment says, and the branches can be exchanged by mistake.

Default: OFF, info. The code uses `Vcl.StdCtrls`.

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

Default: OFF, hint. The code uses `System.Classes`.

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

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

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

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## free-then-nil-to-freeandnil

X.Free followed by X := nil is FreeAndNil(X). Note: FreeAndNil sets X to nil BEFORE the destructor runs.

Two statements that belong together can be separated by a later edit. FreeAndNil states the intent in one call and clears the variable even if the destructor raises.

Default: OFF, hint. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure ReleaseCache(var ACache: TStringList);
begin
  ACache.Free;
  ACache := nil;
end;
```

**Right**

```pascal
procedure ReleaseCache(var ACache: TStringList);
begin
  FreeAndNil(ACache);
end;
```

## local-string-set-empty-at-start

A local string gets '' as the first action of its routine: it is empty already

The compiler sets every local string to an empty text when the routine starts. The line does nothing, and the reader wonders which value it removes.

Default: OFF, hint.

**Wrong**

```pascal
function Greeting(const AName: string; AIsFormal: Boolean): string;
var
  Title: string;
begin
  Title := '';
  if AIsFormal then
    Title := 'Dear ';
  Result := Title + AName;
end;
```

**Right**

```pascal
function Greeting(const AName: string; AIsFormal: Boolean): string;
var
  Title: string;
begin
  if AIsFormal then
    Title := 'Dear ';
  Result := Title + AName;
end;
```

## local-used-only-in-nested-routine

Local variable of a routine that only one of its nested routines uses: declare it there

Row belongs to AddTo, but it stands among the variables of Total. Everybody who changes Total has to read AddTo to learn that no value goes from one to the other.

Default: ON, hint.

**Wrong**

```pascal
function Total(const AValues: array of Integer): Integer;
var
  Sum: Integer;
  Row: Integer;
  Value: Integer;

  procedure AddTo(AValue: Integer);
  begin
    Row := AValue * 2;
    Sum := Sum + Row;
  end;

begin
  Sum := 0;
  for Value in AValues do
    AddTo(Value);
  Result := Sum;
end;
```

**Right**

```pascal
function Total(const AValues: array of Integer): Integer;
var
  Sum: Integer;
  Value: Integer;

  procedure AddTo(AValue: Integer);
  var
    Row: Integer;
  begin
    Row := AValue * 2;
    Sum := Sum + Row;
  end;

begin
  Sum := 0;
  for Value in AValues do
    AddTo(Value);
  Result := Sum;
end;
```

## loop-control-flag

Loop exit driven by a boolean flag -- consider Break (not a fixpoint flag reset in the body, a flag set only in a nested loop, Result, or a flag read after the loop)

A flag that only ends the loop has to be followed through condition and body. Break says where the loop ends.

Default: OFF, hint.

**Wrong**

```pascal
procedure FindFirst(const AValues: array of Integer);
var
  I: Integer;
  Done: Boolean;
begin
  I := 0;
  Done := False;
  while (I <= High(AValues)) and not Done do
  begin
    if AValues[I] < 0 then
      Done := True;
    Inc(I);
  end;
  Writeln(I);
end;
```

**Right**

```pascal
procedure FindFirst(const AValues: array of Integer);
var
  I: Integer;
begin
  I := 0;
  while I <= High(AValues) do
  begin
    Inc(I);
    if AValues[I - 1] < 0 then
      Break;
  end;
  Writeln(I);
end;
```

## magic-literal

Unexplained numeric literal -- extract a named constant

A number without a name does not say what it stands for, and a change has to find every copy of it.

Default: OFF, hint.

**Wrong**

```pascal
function IsOverdue(ADays: Integer): Boolean;
begin
  Result := ADays > 30;
end;
```

**Right**

```pascal
const
  PAYMENT_TERM_DAYS = 30;

function IsOverdue(ADays: Integer): Boolean;
begin
  Result := ADays > PAYMENT_TERM_DAYS;
end;
```

## manual-inrange

Two-sided inclusive bounds check on one value -- System.Math.InRange(X, A, B) states the intent and evaluates X once.

Two comparisons repeat the value, and one of them is easy to get wrong. InRange states the intent.

Default: OFF, hint. The code uses `System.Math`.

**Wrong**

```pascal
function IsPercent(AValue: Integer): Boolean;
begin
  Result := (AValue >= 0) and (AValue <= 100);
end;
```

**Right**

```pascal
function IsPercent(AValue: Integer): Boolean;
begin
  Result := InRange(AValue, 0, 100);
end;
```

## message-chain

Message chain too long -- consider Hide Delegate

The caller depends on every class along the chain. A change to any of them breaks this line, and a nil in the middle is hard to find.

Default: ON, hint.

**Wrong**

```pascal
type
  TCountry = class
  public
    Name: string;
  end;
  TCity = class
  public
    Country: TCountry;
  end;
  TAddress = class
  public
    City: TCity;
  end;
  TCustomer = class
  public
    Address: TAddress;
  end;
  TOrder = class
  public
    Customer: TCustomer;
  end;

function ShipTo(AOrder: TOrder): string;
begin
  Result := AOrder.Customer.Address.City.Country.Name;
end;
```

**Right**

```pascal
type
  TCustomer = class
  private
    FCountryName: string;
  public
    property CountryName: string read FCountryName write FCountryName;
  end;
  TOrder = class
  private
    FCustomer: TCustomer;
  public
    property Customer: TCustomer read FCustomer write FCustomer;
    function ShipToCountry: string;
  end;

function TOrder.ShipToCountry: string;
begin
  Result := FCustomer.CountryName;
end;
```

## method-could-be-static

Method never uses Self or any instance member (nested routines included) -- make it a class function or a free routine (not on an RTTI-attributed method such as a DUnitX \[Test])

The method uses nothing of the object. As a class function it can be called without creating one, and it says so.

Default: OFF, hint.

**Wrong**

```pascal
type
  TTax = class
  public
    function Gross(ANet: Integer): Integer;
  end;

function TTax.Gross(ANet: Integer): Integer;
begin
  Result := ANet * 2;
end;
```

**Right**

```pascal
type
  TTax = class
  public
    class function Gross(ANet: Integer): Integer; static;
  end;

class function TTax.Gross(ANet: Integer): Integer;
begin
  Result := ANet * 2;
end;
```

**Delphi 5**

The directive `static` came with Delphi 2006. In older versions leave it out: a class function works without it.

## middle-man

Class mostly delegates to one field -- Remove Middle Man (inline or expose the delegate)

The class only passes calls on. Every new member of the worker needs another forwarding method.

Default: OFF, info.

**Wrong**

```pascal
type
  TEngine = class
  public
    procedure Start;
    procedure Stop;
    procedure Reset;
  end;
  TCar = class
  private
    FEngine: TEngine;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Start;
    procedure Stop;
    procedure Reset;
  end;

procedure TEngine.Start;
begin
  Writeln('start');
end;

procedure TEngine.Stop;
begin
  Writeln('stop');
end;

procedure TEngine.Reset;
begin
  Writeln('reset');
end;

constructor TCar.Create;
begin
  inherited Create;
  FEngine := TEngine.Create;
end;

destructor TCar.Destroy;
begin
  FEngine.Free;
  inherited;
end;

procedure TCar.Start;
begin
  FEngine.Start;
end;

procedure TCar.Stop;
begin
  FEngine.Stop;
end;

procedure TCar.Reset;
begin
  FEngine.Reset;
end;
```

**Right**

```pascal
type
  TEngine = class
  public
    procedure Start;
  end;
  TCar = class
  private
    FEngine: TEngine;
  public
    constructor Create;
    destructor Destroy; override;
    property Engine: TEngine read FEngine;
  end;

constructor TCar.Create;
begin
  inherited Create;
  FEngine := TEngine.Create;
end;

destructor TCar.Destroy;
begin
  FEngine.Free;
  inherited;
end;

procedure TEngine.Start;
begin
  Writeln('start');
end;
```

## missing-begin-end

The body of this if/else/for/while/with is a single statement without begin..end; bracket it so a later added statement stays inside the branch.

Where does a statement end that holds an if, an else and a loop, and to which if does the else belong? begin and end show it. A short body needs none. The opposite opinion, redundant-begin-end, belongs to the profile style; a project chooses one of the two. Checked with this lint configuration: `{"disabled": ["redundant-begin-end"]}`.

Default: OFF, hint.

**Wrong**

```pascal
procedure Report(AError, AFatal: Boolean);
begin
  if AError then
    if AFatal then
      Writeln('fatal error')
    else
      Writeln('error');
end;
```

**Right**

```pascal
procedure Report(AError, AFatal: Boolean);
begin
  if AError then
  begin
    if AFatal then
      Writeln('fatal error')
    else
      Writeln('error');
  end;
end;
```

## missing-const-param

Parameter is never modified, assigned or passed as var -- declare it const to avoid a copy or refcount (not on a method that may implement an interface method)

A string passed by value costs a reference count and an exception frame on every call. const also tells the reader that it stays as it is.

Default: ON, hint.

**Wrong**

```pascal
procedure Greet(AName: string);
begin
  Writeln('Hello ', AName);
end;
```

**Right**

```pascal
procedure Greet(const AName: string);
begin
  Writeln('Hello ', AName);
end;
```

## mutable-global-variable

Mutable global variable in a unit interface section, or a public class var -- shared mutable state (Fowler Global Data); implementation-section, program-file, threadvar, class-body var and private class var blocks are not reported; a variable only one routine writes (a lazy singleton) is a hint

Every unit can change the value at any time. A wrong value can come from anywhere, and tests and threads get in each other's way.

Default: OFF, info.

**Wrong**

```pascal
var
  RetryCount: Integer = 3;

function MayRetry(AAttempt: Integer): Boolean;
begin
  Result := AAttempt < RetryCount;
end;
```

**Right**

```pascal
const
  RETRY_COUNT = 3;

function MayRetry(AAttempt: Integer): Boolean;
begin
  Result := AAttempt < RETRY_COUNT;
end;
```

## negated-condition-with-else

`if not X then A else B` where the condition is one plain negation (no and / or / xor) and the else branch is not another if: write the positive condition and swap the branches

The reader has to negate the condition in the head to know when the else branch runs.

Default: OFF, hint.

**Wrong**

```pascal
procedure Show(AFound: Boolean);
begin
  if not AFound then
    Writeln('missing')
  else
    Writeln('found');
end;
```

**Right**

```pascal
procedure Show(AFound: Boolean);
begin
  if AFound then
    Writeln('found')
  else
    Writeln('missing');
end;
```

## parameter-always-same-value

Every call gives a parameter the same literal, or no call gives an optional parameter: the parameter is a choice nobody makes; lint-all only

Every call gives False for ADraft, so the branch for drafts never runs. A reader still has to understand it, and each new call has to give a value.

Default: OFF, hint.

**Wrong**

```pascal
unit Reports;

interface

procedure PrintDay;

implementation

procedure PrintPage(const ATitle: string; ADraft: Boolean);
begin
  if ADraft then Writeln('DRAFT');
  Writeln(ATitle);
end;

procedure PrintDay;
begin
  PrintPage('Orders', False);
  PrintPage('Payments', False);
  PrintPage('Returns', False);
end;

end.
```

**Right**

```pascal
unit Reports;

interface

procedure PrintDay;

implementation

procedure PrintPage(const ATitle: string);
begin
  Writeln(ATitle);
end;

procedure PrintDay;
begin
  PrintPage('Orders');
  PrintPage('Payments');
  PrintPage('Returns');
end;

end.
```

## pascal-style-result

A function sets its result by assigning to its own name (F := Expr) instead of Result := Expr. Silent for a recursive read of F on the right-hand side, under the X- switch, inside a nested routine, anonymous method or with body, and when the routine declares a Result of its own

Assigning to the function name is the old form. It looks like a recursive call and cannot be read back.

Default: OFF, hint.

**Wrong**

```pascal
function Twice(AValue: Integer): Integer;
begin
  Twice := AValue * 2;
end;
```

**Right**

```pascal
function Twice(AValue: Integer): Integer;
begin
  Result := AValue * 2;
end;
```

**Delphi 5**

Result exists since Delphi 1.

## pos-for-contains

Comparing Pos(...) with 0 or 1 is a substring test -- use Contains (Pos > 0 / \<> 0 / = 0) or StartsStr/StartsWith (Pos = 1).

A comparison with zero hides the question. Contains asks it directly.

Default: OFF, hint. The code uses `System.SysUtils`.

**Wrong**

```pascal
function HasPath(const AName: string): Boolean;
begin
  Result := Pos('\', AName) > 0;
end;
```

**Right**

```pascal
function HasPath(const AName: string): Boolean;
begin
  Result := AName.Contains('\');
end;
```

**Delphi 5**

String helpers came with Delphi XE3; keep Pos in older versions.

## prefer-case

An if/else-if chain compares the same name with three or more ordinal constants; a case statement states this directly.

A chain of comparisons with the same variable has to be read to the end to see that all branches belong together. case shows it, and the compiler rejects double values.

Default: ON, hint.

**Wrong**

```pascal
type
  TState = (stNew, stOpen, stClosed, stLocked);

function Caption(AState: TState): string;
begin
  if AState = stNew then
    Result := 'new'
  else if AState = stOpen then
    Result := 'open'
  else if AState = stClosed then
    Result := 'closed'
  else
    Result := '';
end;
```

**Right**

```pascal
type
  TState = (stNew, stOpen, stClosed, stLocked);

function Caption(AState: TState): string;
begin
  case AState of
    stNew: Result := 'new';
    stOpen: Result := 'open';
    stClosed: Result := 'closed';
  else
    Result := '';
  end;
end;
```

## primitive-obsession

A routine signature of four or more parameters, every one of a built-in simple type, three or more of the same type: the concept they carry wants its own record or class. Reported where the signature is declared, never on an override. OFF by default

Several parameters of the same simple type are easy to pass in the wrong order, and the compiler cannot help.

Default: OFF, hint.

**Wrong**

```pascal
function Volume(AWidth, AHeight, ADepth, AScale: Integer): Integer;
begin
  Result := AWidth * AHeight * ADepth * AScale;
end;
```

**Right**

```pascal
type
  TBox = record
    Width: Integer;
    Height: Integer;
    Depth: Integer;
  end;

function Volume(const ABox: TBox; AScale: Integer): Integer;
begin
  Result := ABox.Width * ABox.Height * ABox.Depth * AScale;
end;
```

## public-writable-field

SUPERSEDED by public-field -- public class field, expose via a property instead

Every caller can change the field at any time. A property can check the value or be made read-only later without breaking callers.

Default: OFF, info.

**Wrong**

```pascal
type
  TAccount = class
  public
    Balance: Integer;
  end;
```

**Right**

```pascal
type
  TAccount = class
  private
    FBalance: Integer;
  public
    property Balance: Integer read FBalance;
  end;
```

## redundant-begin-end

begin..end around a single statement; the brackets can be removed.

The brackets around a single statement add two lines and no meaning.

Default: OFF, hint.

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

Default: OFF, hint.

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

## regex-compiled-per-call

A routine compiles a constant TRegEx pattern in every call, and a loop calls that routine; lint-all only

The loop looks harmless, because the pattern stands in the routine it calls. It is compiled again for every line, and that takes longer than the match. Create the expression once and hand it over.

Default: OFF, hint. The code uses `System.RegularExpressions`.

**Wrong**

```pascal
function IsNumber(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^\d+$');
end;

function CountNumbers(const ALines: array of string): Integer;
var
  Line: string;
begin
  Result := 0;
  for Line in ALines do
    if IsNumber(Line) then
      Inc(Result);
end;
```

**Right**

```pascal
function IsNumber(const ANumber: TRegEx; const AText: string): Boolean;
begin
  Result := ANumber.IsMatch(AText);
end;

function CountNumbers(const ALines: array of string): Integer;
var
  Line: string;
  Number: TRegEx;
begin
  Result := 0;
  Number := TRegEx.Create('^\d+$');
  for Line in ALines do
    if IsNumber(Number, Line) then
      Inc(Result);
end;
```

**Delphi 5**

Delphi 5 has no TRegEx (Delphi XE brought it); with a library such as TRegExpr the same applies.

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
  private
    FKind: TKind;
  public
    constructor Create(AKind: TKind);
    function Name: string;
    function Corners: Integer;
    function Code: Char;
  end;

constructor TShape.Create(AKind: TKind);
begin
  FKind := AKind;
end;

function TShape.Name: string;
begin
  case FKind of
    skCircle: Result := 'circle';
    skSquare: Result := 'square';
  else
    Result := '';
  end;
end;

function TShape.Corners: Integer;
begin
  case FKind of
    skCircle: Result := 0;
    skSquare: Result := 4;
  else
    Result := -1;
  end;
end;

function TShape.Code: Char;
begin
  case FKind of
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

Default: OFF, hint. The code uses `System.Math`.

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

Default: OFF, hint.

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

## var-param-could-be-out

var parameter that the routine always writes before it reads it: out says so to the caller

var tells the caller to bring a value. Nobody reads it: the caller sets a start value for nothing and has to look into the routine to find that out.

Default: OFF, hint.

**Wrong**

```pascal
type
  TGrid = class
  private
    FColumnWidth: Integer;
    FRowHeight: Integer;
  public
    constructor Create(AColumnWidth, ARowHeight: Integer);
    procedure CellAt(AX, AY: Integer; var AColumn, ARow: Integer);
  end;

constructor TGrid.Create(AColumnWidth, ARowHeight: Integer);
begin
  inherited Create;
  FColumnWidth := AColumnWidth;
  FRowHeight := ARowHeight;
end;

procedure TGrid.CellAt(AX, AY: Integer; var AColumn, ARow: Integer);
begin
  AColumn := AX div FColumnWidth;
  ARow := AY div FRowHeight;
end;
```

**Right**

```pascal
type
  TGrid = class
  private
    FColumnWidth: Integer;
    FRowHeight: Integer;
  public
    constructor Create(AColumnWidth, ARowHeight: Integer);
    procedure CellAt(AX, AY: Integer; out AColumn, ARow: Integer);
  end;

constructor TGrid.Create(AColumnWidth, ARowHeight: Integer);
begin
  inherited Create;
  FColumnWidth := AColumnWidth;
  FRowHeight := ARowHeight;
end;

procedure TGrid.CellAt(AX, AY: Integer; out AColumn, ARow: Integer);
begin
  AColumn := AX div FColumnWidth;
  ARow := AY div FRowHeight;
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
