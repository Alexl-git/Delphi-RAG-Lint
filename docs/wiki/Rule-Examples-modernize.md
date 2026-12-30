# Rule examples: modernize

All groups: [Rule examples](Rule-Examples).

## argument-equals-default

The last arguments of a call repeat the default values of their parameters

The parameter has this value anyway. The reader wonders what False means here and why somebody wrote it.

Default: OFF, hint.

**Wrong**

```pascal
procedure PrintPage(ANumber: Integer; ALandscape: Boolean = False);
begin
  Writeln(ANumber, ALandscape);
end;

procedure PrintFirstPage;
begin
  PrintPage(1, False);
end;
```

**Right**

```pascal
procedure PrintPage(ANumber: Integer; ALandscape: Boolean = False);
begin
  Writeln(ANumber, ALandscape);
end;

procedure PrintFirstPage;
begin
  PrintPage(1);
end;
```

## comparison-plus-one

X >= Y + 1 on whole numbers is X > Y

"At least one more than the limit" is a long way to say "more than the limit". At the largest number the addition even overflows.

Default: OFF, hint.

**Wrong**

```pascal
function IsOverLimit(ACount, ALimit: Integer): Boolean;
begin
  Result := ACount >= ALimit + 1;
end;
```

**Right**

```pascal
function IsOverLimit(ACount, ALimit: Integer): Boolean;
begin
  Result := ACount > ALimit;
end;
```

## exception-create-format

E.Create(Format(..)) is E.CreateFmt(..)

CreateFmt does both in one step and is what every Delphi developer expects to read.

Default: OFF, hint. The code uses `System.SysUtils`.

**Wrong**

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    raise EOrderError.Create(Format('Not a valid amount: %d', [AAmount]));
end;
```

**Right**

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    raise EOrderError.CreateFmt('Not a valid amount: %d', [AAmount]);
end;
```

## hand-kept-loop-counter

A counter raised by one on every pass of a for loop repeats the loop variable

The second counter repeats the loop variable. It has to be initialised and raised by hand, and the two can drift apart.

Default: OFF, hint.

**Wrong**

```pascal
procedure Twice(const ASource: TArray<Integer>; var ATarget: TArray<Integer>);
var
  I, Used: Integer;
begin
  Used := 0;
  for I := 0 to High(ASource) do
  begin
    ATarget[Used] := ASource[I] * 2;
    Inc(Used);
  end;
end;
```

**Right**

```pascal
procedure Twice(const ASource: TArray<Integer>; var ATarget: TArray<Integer>);
var
  I: Integer;
begin
  for I := 0 to High(ASource) do
    ATarget[I] := ASource[I] * 2;
end;
```

**Delphi 5**

TArray came with Delphi 2009. In older versions declare the type: `type TValues = array of Integer`, with the element type that you need.

## hand-written-rtl-loop

A loop that copies, clears, searches or repeats one element at a time where the RTL has one call

A loop that builds a repeated character has to be read to be understood. StringOfChar says it in one call.

Default: OFF, hint.

**Wrong**

```pascal
function Rule(AWidth: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to AWidth do
    Result := Result + '-';
end;
```

**Right**

```pascal
function Rule(AWidth: Integer): string;
begin
  Result := StringOfChar('-', AWidth);
end;
```

## ifthen-to-if-expression

Both branches assign the same target -- Delphi 13 allows X := if C then A else B in one statement.

Both branches do the same thing, assign one variable; only the value differs. The if expression of Delphi 13 says that in one line, and no branch can forget the assignment.

Default: OFF, hint.

**Wrong**

```pascal
function ShippingCost(ATotal: Currency): Currency;
begin
  if ATotal >= 50 then
    Result := 0
  else
    Result := 4.90;
end;
```

**Right**

```pascal
function ShippingCost(ATotal: Currency): Currency;
begin
  Result := if ATotal >= 50 then 0 else 4.90;
end;
```

**Delphi 5**

The if expression needs Delphi 13. In older versions the if statement is the right form.

## index-loop-to-for-in

Index loop only reads Items\[I] -- a for..in loop is shorter and cannot go out of range

The index is only used to fetch the item. A for..in loop names the item itself and has no bounds that can be wrong.

Default: OFF, hint. The code uses `System.Classes`.

**Wrong**

```pascal
procedure PrintAll(ANames: TStrings);
var
  I: Integer;
begin
  for I := 0 to ANames.Count - 1 do
    Writeln(ANames[I]);
end;
```

**Right**

```pascal
procedure PrintAll(ANames: TStrings);
var
  Name: string;
begin
  for Name in ANames do
    Writeln(Name);
end;
```

**Delphi 5**

for..in needs Delphi 2005. In older versions the index loop is the right form.

## is-not-operator

not (X is T) can be written X is not T (Delphi 13) -- the negation then reads as part of the type test.

The word not stands far from the test it turns around, and without the parentheses the line means something else. "is not" of Delphi 13 reads as one test.

Default: OFF, hint. The code uses `Vcl.StdCtrls`.

**Wrong**

```pascal
procedure MarkDone(Sender: TObject);
begin
  if not (Sender is TButton) then
    Exit;
  TButton(Sender).Caption := 'Done';
end;
```

**Right**

```pascal
procedure MarkDone(Sender: TObject);
begin
  if Sender is not TButton then
    Exit;
  TButton(Sender).Caption := 'Done';
end;
```

**Delphi 5**

"is not" needs Delphi 13. In older versions `not (Sender is TButton)`, with the parentheses, is the right form.

## legacy-initialization-section

A unit ending in begin .. end. uses the legacy form of the initialization section; write initialization instead (the same code runs).

A begin at the end of a unit looks like a main program and hides that the code runs when the program starts. The word initialization says it, and a finalization section can follow.

Default: ON, hint.

**Wrong**

```pascal
unit StreamedClasses;

interface

implementation

uses
  System.Classes;

begin
  RegisterClass(TStringList);
end.
```

**Right**

```pascal
unit StreamedClasses;

interface

implementation

uses
  System.Classes;

initialization
  RegisterClass(TStringList);
end.
```

## legacy-object-type

object is the legacy Turbo Pascal object type; use a class or a record.

The old object type has no reference semantics and no full support in newer language features. A record or a class does the job.

Default: OFF, hint.

**Wrong**

```pascal
type
  TPoint3 = object
    X, Y, Z: Integer;
  end;
```

**Right**

```pascal
type
  TPoint3 = record
    X, Y, Z: Integer;
  end;
```

## legacy-stack-queue

Non-generic stack or queue read through a cast

The list returns a plain TObject. The cast is not checked, and a wrong item shows only when it is used.

Default: OFF, hint. The code uses `System.Classes, System.Contnrs, System.Generics.Collections`.

**Wrong**

```pascal
procedure Handle(AStack: TObjectStack);
begin
  Writeln(TStringList(AStack.Pop).Count);
end;
```

**Right**

```pascal
procedure Handle(AStack: TStack<TStringList>);
begin
  Writeln(AStack.Pop.Count);
end;
```

**Delphi 5**

Generics came with Delphi 2009; in Delphi 5 cast with as, which checks the class.

## legacy-tlist

Non-generic list read through a cast

A TList takes any pointer, and the cast believes you. With TList<TPerson> the compiler refuses a wrong item, and no cast is needed.

Default: OFF, hint. The code uses `System.Classes, System.Generics.Collections`.

**Wrong**

```pascal
type
  TPerson = class
  strict private
    FAge: Integer;
  public
    property Age: Integer read FAge write FAge;
  end;

function AgeOfFirst(APeople: TList): Integer;
begin
  Result := TPerson(APeople[0]).Age;
end;
```

**Right**

```pascal
type
  TPerson = class
  strict private
    FAge: Integer;
  public
    property Age: Integer read FAge write FAge;
  end;

function AgeOfFirst(APeople: TList<TPerson>): Integer;
begin
  Result := APeople[0].Age;
end;
```

**Delphi 5**

Generics need Delphi 2009. In older versions write a small descendant of TList with a typed Items property, so that the cast stands in one place.

## manual-min-max

An if that picks the smaller or larger number, or clamps one: Min, Max, EnsureRange

The reader has to follow a test and an assignment to see that this is the smaller of two values. Min says it, and nobody can turn the operator around by mistake.

Default: OFF, hint. The code uses `System.Math`.

**Wrong**

```pascal
procedure LimitRows(var ARowCount: Integer; APageSize: Integer);
begin
  if ARowCount > APageSize then
    ARowCount := APageSize;
end;
```

**Right**

```pascal
procedure LimitRows(var ARowCount: Integer; APageSize: Integer);
begin
  ARowCount := Min(ARowCount, APageSize);
end;
```

## unreadable-literal

Long numeric literal without digit separators -- write 1\_000\_000 (Delphi 11 and later) so the magnitude reads at a glance.

Nobody sees at a glance whether this is 10 or 100 million. Delphi 11 and later allow an underscore between the digits. Seven digits or more are reported. A constant spelled as in a C header is left alone: `isc_no_meta_update = 335544351` is a code, and nobody reads its size.

Default: OFF, hint.

**Wrong**

```pascal
const
  MaxFileSize = 100000000;
```

**Right**

```pascal
const
  MaxFileSize = 100_000_000;
```

**Delphi 5**

Digit separators need Delphi 11. In older versions write a product: `100 * 1000 * 1000`.

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
