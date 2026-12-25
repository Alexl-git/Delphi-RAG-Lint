# Rule examples: bug patterns, E-M

All groups: [Rule examples](Rule-Examples).

## empty-case-branch

Empty case branch -- the label has no statement (forgotten body, or add a comment if intentional).

Is nothing to do for a lost parcel, or did somebody forget it? The reader cannot know. If it is meant, say so.

Default: ON, info.

**Wrong**

```pascal
type
  TParcelState = (psSent, psArrived, psLost);

procedure PrintState(AState: TParcelState);
begin
  case AState of
    psSent: Writeln('on its way');
    psArrived: Writeln('arrived');
    psLost: ;
  end;
end;
```

**Right**

```pascal
type
  TParcelState = (psSent, psArrived, psLost);

procedure PrintState(AState: TParcelState);
begin
  case AState of
    psSent: Writeln('on its way');
    psArrived: Writeln('arrived');
    psLost: Writeln('lost, please call us');
  end;
end;
```

## empty-conditional

Empty then/else branch is a no-op -- a stray ';' after 'then'/'else', a missing statement, or an empty begin..end.

The semicolon after "then" ends the if. The next line always runs, so the list is emptied every time.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure ClearIfFull(ALines: TStrings; AMax: Integer);
begin
  if ALines.Count > AMax then;
    ALines.Clear;
end;
```

**Right**

```pascal
procedure ClearIfFull(ALines: TStrings; AMax: Integer);
begin
  if ALines.Count > AMax then
    ALines.Clear;
end;
```

## empty-except

Empty except block silently swallows every exception -- log it or re-raise.

Every error disappears here: the wrong password, the full disk, the access violation. The user sees "saved", and the file is not there.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure SaveNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.SaveToFile(AFileName, TEncoding.UTF8);
  except
  end;
end;
```

**Right**

```pascal
procedure SaveNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.SaveToFile(AFileName, TEncoding.UTF8);
  except
    on E: EFCreateError do
      Writeln('Not saved: ' + E.Message);
  end;
end;
```

## empty-finally

Empty finally block does nothing -- remove it, or release the resource it was meant to free.

The block promises a clean-up and does nothing. Here EndUpdate was forgotten, and the list stays frozen.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure FillList(ATarget, ASource: TStrings);
begin
  ATarget.BeginUpdate;
  try
    ATarget.Assign(ASource);
  finally
  end;
end;
```

**Right**

```pascal
procedure FillList(ATarget, ASource: TStrings);
begin
  ATarget.BeginUpdate;
  try
    ATarget.Assign(ASource);
  finally
    ATarget.EndUpdate;
  end;
end;
```

## empty-loop-body

Empty loop body -- a stray ';' after 'do', or a busy-wait that should sleep/yield.

The semicolon after "do" is the whole body. The loop counts and does nothing, and then one single star is printed.

Default: ON, warning.

**Wrong**

```pascal
procedure PrintStars(ACount: Integer);
var
  I: Integer;
begin
  for I := 1 to ACount do;
    Write('*');
end;
```

**Right**

```pascal
procedure PrintStars(ACount: Integer);
var
  I: Integer;
begin
  for I := 1 to ACount do
    Write('*');
end;
```

## empty-on-handler

Empty exception handler ('on ... do ;') silently swallows the exception -- log it or re-raise.

The handler catches the error and tells nobody. The user works on with an empty list and saves it over the good file.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on EFOpenError do ;
  end;
end;
```

**Right**

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on E: EFOpenError do
      Writeln('No names loaded: ' + E.Message);
  end;
end;
```

## empty-procedure-body

Empty procedure/function body

The caller believes that the order was saved. A routine that is not written yet should say so loudly.

Default: ON, info.

**Wrong**

```pascal
procedure SaveOrder(ANumber: Integer);
begin
end;
```

**Right**

```pascal
procedure SaveOrder(ANumber: Integer);
begin
  Writeln('Order ', ANumber, ' saved');
end;
```

## enum-bare-read-scoped

A bare name spelled like a value of a visible $SCOPEDENUMS ON enum -- warning when it binds to another symbol of that name and the types say the enum may be meant (that symbol, or the site target, is of the enum type), hint when it stays unbound and nothing else carries the name (E2003); write TEnum.Value

With $SCOPEDENUMS ON the short name is not the value of the enumeration. Here the compiler takes the constant of the same name, and the comparison asks for something else.

Default: ON, warning.

**Wrong**

```pascal
{$SCOPEDENUMS ON}
type
  TLevel = (Low, Medium, High);

const
  Medium: TLevel = TLevel.High;

function MayWait(ALevel: TLevel): Boolean;
begin
  Result := (ALevel <> TLevel.High) and ((ALevel = TLevel.Low) or (ALevel = Medium));
end;
```

**Right**

```pascal
{$SCOPEDENUMS ON}
type
  TLevel = (Low, Medium, High);

function MayWait(ALevel: TLevel): Boolean;
begin
  Result := (ALevel <> TLevel.High) and ((ALevel = TLevel.Low) or (ALevel = TLevel.Medium));
end;
```

**Delphi 5**

Scoped enumerations came with Delphi 2009. In older versions a prefix keeps the names apart: `lvLow, lvMedium, lvHigh`.

## enum-explicit-values-no-rtti

An enum declaration whose explicit values are not the natural ordinals 0..n ((Elem1 = -2, Elem2 = 0) or (a = 1, b)): the enum carries no RTTI, so GetEnumName, TValue, published properties and streaming cannot use it. OFF by default

For an enumeration whose numbers do not count 0, 1, 2 the compiler keeps no names. GetEnumName and the streaming of forms do not work for it, and the error comes only at run time. Keep the plain enumeration and translate the numbers in one place.

Default: OFF, hint. The code uses `System.TypInfo`.

**Wrong**

```pascal
type
  THttpState = (hsOk = 200, hsNotFound = 404);

function StateText(AState: THttpState): string;
begin
  Result := if AState = hsOk then 'hsOk' else 'hsNotFound';
end;
```

**Right**

```pascal
type
  THttpState = (hsOk, hsNotFound);

const
  HttpCodes: array[THttpState] of Integer = (200, 404);

function StateText(AState: THttpState): string;
begin
  Result := GetEnumName(TypeInfo(THttpState), Ord(AState));
end;
```

## enum-ordinal-cast

A hard-coded enum ordinal -- a literal cast to an enum type TEnum(5), an enum's ordinal compared with a literal (Ord(X) = 3), or case Ord(X) of with literal labels; inserting or reordering a value silently changes the meaning. Ord() against Ord(), a negative sentinel TEnum(-1) and an enum whose values are all pinned (= N) are exempt; one dl:ok on the enum TYPE line reviews every cast of it

What is state 2? And when somebody puts a new state in front, 2 means something else, without any message from the compiler.

Default: ON, warning.

**Wrong**

```pascal
type
  TOrderState = (osOpen, osShipped, osPaid);

function IsPaid(AState: TOrderState): Boolean;
begin
  Result := Ord(AState) = 2;
end;
```

**Right**

```pascal
type
  TOrderState = (osOpen, osShipped, osPaid);

function IsPaid(AState: TOrderState): Boolean;
begin
  Result := AState = osPaid;
end;
```

## enum-raw-literal

An enum value read as a character (Char / AnsiChar / Chr, with or without Ord) and compared with, case'd over or assigned a char literal, or an enum cast from the ordinal of a char literal: name the enum member. The integer-literal shapes are enum-ordinal-cast's. OFF by default

The letter B says nothing, and when the enumeration changes, it silently means another value. The name of the value does not need a decoder.

Default: OFF, hint.

**Wrong**

```pascal
type
  TPayment = (pmCash = 65, pmBank = 66);

function IsBank(APayment: TPayment): Boolean;
begin
  Result := Char(APayment) = 'B';
end;
```

**Right**

```pascal
type
  TPayment = (pmCash = 65, pmBank = 66);

function IsBank(APayment: TPayment): Boolean;
begin
  Result := APayment = pmBank;
end;
```

## enum-read-inside-with

A bare name inside a with body names an enum value AND a member of the with-target -- the compiler binds the member, drag-lint's index records the enum value

Inside "with" the name Paid is the property of the order, not the value of the enumeration. The compiler takes the property, and the reader takes the other one.

Default: ON, warning.

**Wrong**

```pascal
type
  TOrderState = (Open, Paid);

  TOrder = class
  strict private
    FPaid: TOrderState;
  public
    property Paid: TOrderState read FPaid write FPaid;
  end;

function NewOrder(AState: TOrderState): TOrder;
begin
  Result := TOrder.Create;
  Result.Paid := AState;
end;

function StateOfNewOrder: TOrderState;
begin
  with NewOrder(Open) do
    Result := Paid;
end;
```

**Right**

```pascal
type
  TOrderState = (Open, Paid);

  TOrder = class
  strict private
    FPaid: TOrderState;
  public
    property Paid: TOrderState read FPaid write FPaid;
  end;

function NewOrder(AState: TOrderState): TOrder;
begin
  Result := TOrder.Create;
  Result.Paid := AState;
end;

function StateOfNewOrder: TOrderState;
var
  Order: TOrder;
begin
  Order := NewOrder(TOrderState.Open);
  try
    Order.Paid := TOrderState.Paid;
    Result := Order.Paid;
  finally
    Order.Free;
  end;
end;
```

## epsilon-compare-without-abs

A - B \< Eps without Abs is also True when A is far below B

When the weight is far below the target, the difference is a large negative number, and that is below every limit. -1000 counts as equal to 5.

Default: OFF, warning.

**Wrong**

```pascal
function SameWeight(AWeight, ATarget: Double): Boolean;
const
  Epsilon = 0.001;
begin
  Result := AWeight - ATarget < Epsilon;
end;
```

**Right**

```pascal
function SameWeight(AWeight, ATarget: Double): Boolean;
const
  Epsilon = 0.001;
begin
  Result := Abs(AWeight - ATarget) < Epsilon;
end;
```

## epsilon-too-small

Float comparison Abs(A - B) \< epsilon with an epsilon at or below 1E-300 (MinDouble, 5E-324) -- never true for real values

MinDouble is the smallest number there is, not the smallest useful difference. The comparison is as strict as "=", and 0.1 + 0.2 is not 0.3. SameValue chooses a limit that fits the values.

Default: OFF, warning. The code uses `System.Math`.

**Wrong**

```pascal
function SameWeight(AFirst, ASecond: Double): Boolean;
begin
  Result := Abs(AFirst - ASecond) < MinDouble;
end;
```

**Right**

```pascal
function SameWeight(AFirst, ASecond: Double): Boolean;
begin
  Result := SameValue(AFirst, ASecond);
end;
```

**Delphi 5**

SameValue came with Delphi 6. Write `Abs(AFirst - ASecond) < 0.000001`, with a limit that fits your values.

## equals-constant-result

Equals override always returns the same answer

All articles are equal, says this class. A list finds the first one whatever you look for, and a dictionary keeps only one.

Default: OFF, warning.

**Wrong**

```pascal
type
  TArticle = class
  public
    function Equals(Obj: TObject): Boolean; override;
    function GetHashCode: Integer; override;
  end;

function TArticle.Equals(Obj: TObject): Boolean;
begin
  Result := True;
end;

function TArticle.GetHashCode: Integer;
begin
  Result := 1;
end;
```

**Right**

```pascal
type
  TArticle = class
  strict private
    FNumber: Integer;
  public
    function Equals(Obj: TObject): Boolean; override;
    function GetHashCode: Integer; override;
    property Number: Integer read FNumber write FNumber;
  end;

function TArticle.Equals(Obj: TObject): Boolean;
begin
  Result := (Obj is TArticle) and (TArticle(Obj).Number = FNumber);
end;

function TArticle.GetHashCode: Integer;
begin
  Result := FNumber;
end;
```

## equals-overload-not-override

Equals(T) declared without an override of Equals(TObject): the RTL never calls it

The list calls Equals(TObject), and this class did not change that one. Your method is never used, and equal articles count as different.

Default: OFF, warning.

**Wrong**

```pascal
type
  TArticle = class
  strict private
    FNumber: Integer;
  public
    function Equals(AOther: TArticle): Boolean;
    property Number: Integer read FNumber write FNumber;
  end;

function TArticle.Equals(AOther: TArticle): Boolean;
begin
  Result := (AOther <> nil) and (AOther.Number = FNumber);
end;
```

**Right**

```pascal
type
  TArticle = class
  strict private
    FNumber: Integer;
  public
    function Equals(Obj: TObject): Boolean; override;
    function GetHashCode: Integer; override;
    property Number: Integer read FNumber write FNumber;
  end;

function TArticle.Equals(Obj: TObject): Boolean;
begin
  Result := (Obj is TArticle) and (TArticle(Obj).Number = FNumber);
end;

function TArticle.GetHashCode: Integer;
begin
  Result := FNumber;
end;
```

## equals-unrelated-types

Objects of unrelated classes compared (A.Equals(B), A.ClassType = TFoo): never equal

An order is never an invoice, so the answer is always False. The wrong variable was compared.

Default: ON, warning.

**Wrong**

```pascal
type
  TOrder = class
  end;

  TInvoice = class
  end;

function SameOrder(AOrder: TOrder; AInvoice: TInvoice): Boolean;
begin
  Result := AOrder.Equals(AInvoice);
end;
```

**Right**

```pascal
type
  TOrder = class
  end;

function SameOrder(AOrder, AOther: TOrder): Boolean;
begin
  Result := AOrder.Equals(AOther);
end;
```

## equals-without-gethashcode

Equals overridden without GetHashCode (or the reverse)

A dictionary first asks for the hash code. Two articles with the same number give different ones, so the dictionary keeps both, and ContainsKey says no.

Default: ON, warning.

**Wrong**

```pascal
type
  TArticle = class
  strict private
    FNumber: Integer;
  public
    function Equals(Obj: TObject): Boolean; override;
    property Number: Integer read FNumber write FNumber;
  end;

function TArticle.Equals(Obj: TObject): Boolean;
begin
  Result := (Obj is TArticle) and (TArticle(Obj).Number = FNumber);
end;
```

**Right**

```pascal
type
  TArticle = class
  strict private
    FNumber: Integer;
  public
    function Equals(Obj: TObject): Boolean; override;
    function GetHashCode: Integer; override;
    property Number: Integer read FNumber write FNumber;
  end;

function TArticle.Equals(Obj: TObject): Boolean;
begin
  Result := (Obj is TArticle) and (TArticle(Obj).Number = FNumber);
end;

function TArticle.GetHashCode: Integer;
begin
  Result := FNumber;
end;
```

**Delphi 5**

Equals and GetHashCode came with Delphi 2009.

## equals-without-nil-check

Equals override reads its argument without a nil or class test

Everybody may call Equals with nil or with another object. The cast then reads memory that is no article: an access violation, or a wrong yes.

Default: ON, warning.

**Wrong**

```pascal
type
  TArticle = class
  strict private
    FNumber: Integer;
  public
    function Equals(Obj: TObject): Boolean; override;
    function GetHashCode: Integer; override;
    property Number: Integer read FNumber write FNumber;
  end;

function TArticle.Equals(Obj: TObject): Boolean;
begin
  Result := TArticle(Obj).Number = FNumber;
end;

function TArticle.GetHashCode: Integer;
begin
  Result := FNumber;
end;
```

**Right**

```pascal
type
  TArticle = class
  strict private
    FNumber: Integer;
  public
    function Equals(Obj: TObject): Boolean; override;
    function GetHashCode: Integer; override;
    property Number: Integer read FNumber write FNumber;
  end;

function TArticle.Equals(Obj: TObject): Boolean;
begin
  Result := (Obj is TArticle) and (TArticle(Obj).Number = FNumber);
end;

function TArticle.GetHashCode: Integer;
begin
  Result := FNumber;
end;
```

## evaluation-order-dependence

One expression, argument list or array constructor in which a call changes something another part uses: Foo(Bump(I), I), \[Next, Next], S.Pop - S.Pop. Delphi promises no order for operands and arguments, so the value can change with the compiler (CWE-758). Only effects the index proves count; needs --db

Which side is calculated first? Delphi does not promise it. Another compiler version, or 64 bits instead of 32, and the result is a different one.

Default: ON, warning.

**Wrong**

```pascal
type
  TCounter = class
  strict private
    FValue: Integer;
  public
    function Next: Integer;
  end;

function TCounter.Next: Integer;
begin
  Inc(FValue);
  Result := FValue;
end;

function Difference(ACounter: TCounter): Integer;
begin
  Result := ACounter.Next - ACounter.Next;
end;
```

**Right**

```pascal
type
  TCounter = class
  strict private
    FValue: Integer;
  public
    function Next: Integer;
  end;

function TCounter.Next: Integer;
begin
  Inc(FValue);
  Result := FValue;
end;

function Difference(ACounter: TCounter): Integer;
var
  First, Second: Integer;
begin
  First := ACounter.Next;
  Second := ACounter.Next;
  Result := First - Second;
end;
```

## event-call-without-assigned

Event field called without an Assigned check

Nobody has to connect the event. Without a handler the call jumps to address 0, and the user of your component gets an access violation.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TImporter = class
  strict private
    FOnDone: TNotifyEvent;
  public
    procedure Run;
    property OnDone: TNotifyEvent read FOnDone write FOnDone;
  end;

procedure TImporter.Run;
begin
  Writeln('importing');
  FOnDone(Self);
end;
```

**Right**

```pascal
type
  TImporter = class
  strict private
    FOnDone: TNotifyEvent;
  public
    procedure Run;
    property OnDone: TNotifyEvent read FOnDone write FOnDone;
  end;

procedure TImporter.Run;
begin
  Writeln('importing');
  if Assigned(FOnDone) then
    FOnDone(Self);
end;
```

## except-handler-order

A later exception handler is shadowed by an earlier one

The handlers are tried from top to bottom. EStreamError also takes EFOpenError, its descendant, so the second handler never runs. The special case comes first.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on E: EStreamError do
      Writeln('Cannot read: ' + E.Message);
    on E: EFOpenError do
      Writeln('No such file: ' + E.Message);
  end;
end;
```

**Right**

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on E: EFOpenError do
      Writeln('No such file: ' + E.Message);
    on E: EStreamError do
      Writeln('Cannot read: ' + E.Message);
  end;
end;
```

## except-only-reraises

try..except whose handlers only raise the exception again has no effect

The error is caught and thrown again, and nothing happens in between. Five lines that a reader has to understand, only to find out that they do nothing.

Default: ON, hint. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    raise;
  end;
end;
```

**Right**

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  ANames.LoadFromFile(AFileName, TEncoding.UTF8);
end;
```

## exception-as-loop-control

Inside a loop an exception is raised and caught again only to skip a value

An exception is slow, and the debugger stops at each one. Ten thousand lines without a number take minutes. TryStrToInt gives a plain yes or no.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure PrintNumbers(ALines: TStrings);
var
  Line: string;
  Value: Integer;
begin
  for Line in ALines do
  begin
    try
      Value := StrToInt(Line);
    except
      Value := 0;
    end;
    Writeln(Value);
  end;
end;
```

**Right**

```pascal
procedure PrintNumbers(ALines: TStrings);
var
  Line: string;
  Value: Integer;
begin
  for Line in ALines do
  begin
    if not TryStrToInt(Line, Value) then
      Value := 0;
    Writeln(Value);
  end;
end;
```

**Delphi 5**

TryStrToInt came with Delphi 6. In older versions use `StrToIntDef(Line, 0)`.

## exception-constructed-but-not-raised

Exception E...Create(...) constructed as a statement but never raised

The word raise is missing. The object is created and forgotten, and the program goes on with the wrong amount.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    EOrderError.Create('The amount must be positive');
end;
```

**Right**

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    raise EOrderError.Create('The amount must be positive');
end;
```

## exception-empty-message

Exception raised with an empty message

The user sees an empty window with an OK button, and so do you, in the only screenshot he sends.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    raise EOrderError.Create('');
end;
```

**Right**

```pascal
type
  EOrderError = class(Exception);

procedure CheckAmount(AAmount: Integer);
begin
  if AAmount <= 0 then
    raise EOrderError.CreateFmt('The amount must be positive, not %d', [AAmount]);
end;
```

## exception-escapes-thread

Thread body has no top-level try..except -- an unhandled exception silently ends the thread

An exception that leaves Execute ends the thread without a word. The export stops in the middle, and the program looks as if all went well.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
type
  TExportThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TExportThread.Execute;
begin
  RmDir('export');
end;
```

**Right**

```pascal
type
  TExportThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TExportThread.Execute;
begin
  try
    RmDir('export');
  except
    on E: Exception do
      Writeln('Export failed: ' + E.Message);
  end;
end;
```

## exception-freed

Exception object freed by hand in its handler

Delphi frees the exception itself when the handler ends. Freed twice, it damages the memory, and the program crashes later in another place.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on E: EFOpenError do
    begin
      Writeln(E.Message);
      E.Free;
    end;
  end;
end;
```

**Right**

```pascal
procedure LoadNames(ANames: TStrings; const AFileName: string);
begin
  try
    ANames.LoadFromFile(AFileName, TEncoding.UTF8);
  except
    on E: EFOpenError do
      Writeln(E.Message);
  end;
end;
```

## exhaustive-enum-case

case on an enum type omits some members and has no else (store-aware; same-file enums covered without a DB)

A lost parcel gets no text at all. When a state is added later, nobody finds this place. Name every value, or add an else that says what happens to the rest.

Default: OFF, warning.

**Wrong**

```pascal
type
  TParcelState = (psSent, psArrived, psLost);

procedure PrintState(AState: TParcelState);
begin
  case AState of
    psSent: Writeln('on its way');
    psArrived: Writeln('arrived');
  end;
end;
```

**Right**

```pascal
type
  TParcelState = (psSent, psArrived, psLost);

procedure PrintState(AState: TParcelState);
begin
  case AState of
    psSent: Writeln('on its way');
    psArrived: Writeln('arrived');
    psLost: Writeln('lost, please call us');
  end;
end;
```

## explicit-bitwise-not

not \<literal> is evaluated in the literal's own integer type (Integer / Cardinal / Int64), not in the type of the context -- write the type: not Byte($0F), not Cardinal($0F), or use a typed constant.

$0F is an Integer, so "not $0F" is -16, not $F0. The comparison with a byte is never true.

Default: OFF, hint.

**Wrong**

```pascal
function IsHighNibble(AValue: Byte): Boolean;
begin
  Result := AValue = not $0F;
end;
```

**Right**

```pascal
function IsHighNibble(AValue: Byte): Boolean;
begin
  Result := AValue = Byte(not Byte($0F));
end;
```

## field-could-be-local

Private field is used in one routine only and written before it is read: it could be a local variable

The field is needed only while one method runs, but it lives as long as the object. A reader has to search the whole class to know that, and two threads disturb each other.

Default: ON, hint.

**Wrong**

```pascal
type
  TReport = class
  strict private
    FTotal: Integer;
  public
    function Sum(const AValues: array of Integer): Integer;
  end;

function TReport.Sum(const AValues: array of Integer): Integer;
var
  Value: Integer;
begin
  FTotal := 0;
  for Value in AValues do
    FTotal := FTotal + Value;
  Result := FTotal;
end;
```

**Right**

```pascal
type
  TReport = class
  public
    function Sum(const AValues: array of Integer): Integer;
  end;

function TReport.Sum(const AValues: array of Integer): Integer;
var
  Value: Integer;
begin
  Result := 0;
  for Value in AValues do
    Result := Result + Value;
end;
```

## field-written-under-read-lock

A field of the class is written between BeginRead and EndRead of a read-write lock: the readers that share the lock race on it (CWE-362). Needs --db

Many readers hold the read lock at the same time. Two of them count up together, and one of the two is lost. Who writes needs the write lock.

Default: OFF, error. The code uses `System.SysUtils`.

**Wrong**

```pascal
type
  TPriceList = class
  strict private
    FLock: IReadWriteSync;
    FHits: Integer;
  public
    constructor Create;
    procedure CountHit;
    property Hits: Integer read FHits;
  end;

constructor TPriceList.Create;
begin
  inherited;
  FLock := TMultiReadExclusiveWriteSynchronizer.Create;
end;

procedure TPriceList.CountHit;
begin
  FLock.BeginRead;
  try
    Inc(FHits);
  finally
    FLock.EndRead;
  end;
end;
```

**Right**

```pascal
type
  TPriceList = class
  strict private
    FLock: IReadWriteSync;
    FHits: Integer;
  public
    constructor Create;
    procedure CountHit;
    property Hits: Integer read FHits;
  end;

constructor TPriceList.Create;
begin
  inherited;
  FLock := TMultiReadExclusiveWriteSynchronizer.Create;
end;

procedure TPriceList.CountHit;
begin
  FLock.BeginWrite;
  try
    Inc(FHits);
  finally
    FLock.EndWrite;
  end;
end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
