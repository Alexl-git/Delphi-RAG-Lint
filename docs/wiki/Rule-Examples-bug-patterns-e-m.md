# Rule examples: bug patterns, E-M

All groups: [Rule examples](Rule-Examples).

## empty-case-branch

Empty case branch -- the label has no statement (forgotten body, or add a comment if intentional).

Is nothing to do for a lost parcel, or did somebody forget it? The reader cannot know. If it is meant, say so.

Default: OFF, info.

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

Default: OFF, warning. The code uses `System.Classes`.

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

Default: OFF, warning. The code uses `System.SysUtils, System.Classes`.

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

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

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

Empty exception handler ('on ... do ;') silently swallows the exception -- log it or re-raise; a wanted one takes a dl:ok marker with the reason.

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

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

## empty-procedure-body

Empty procedure/function body

The caller believes that the order was saved. A routine that is not written yet should say so loudly.

Default: OFF, info.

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

A bare name inside a with body names an enum value AND a member of the with-target -- the compiler binds the member, the reader takes the enum value

Inside "with" the name Paid is the property of the order, not the value of the enumeration. The compiler takes the property, and the reader takes the other one. The index knows the property too when it knows the type of every target; here it does not know TStrings, because no library index is in use.

Default: ON, warning. The code uses `System.Classes`.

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

function StateOfNewOrder(Lines: TStrings): TOrderState;
begin
  with Lines, NewOrder(Open) do
  begin
    Add('new order');
    Result := Paid;
  end;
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

function StateOfNewOrder(Lines: TStrings): TOrderState;
var
  Order: TOrder;
begin
  Lines.Add('new order');
  Order := NewOrder(TOrderState.Open);
  try
    Order.Paid := TOrderState.Paid;
    Result := Order.Paid;
  finally
    Order.Free;
  end;
end;
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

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

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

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

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## event-call-without-assigned

Event field called without an Assigned check

Nobody has to connect the event. Without a handler the call jumps to address 0, and the user of your component gets an access violation.

Default: OFF, warning. The code uses `System.Classes`.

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

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## event-never-fired

An event of a class that no code calls: a handler can be assigned and never runs; lint-all only

You double-click the event in the Object Inspector, write the handler, and nothing happens. The property is there, the field is there, and the line that calls it was forgotten. Call the event at the place it is named after, or remove the property.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TLoader = class
  private
    FOnDone: TNotifyEvent;
  public
    procedure Load;
    property OnDone: TNotifyEvent read FOnDone write FOnDone;
  end;

procedure TLoader.Load;
begin
  Writeln('loaded');
end;
```

**Right**

```pascal
type
  TLoader = class
  private
    FOnDone: TNotifyEvent;
  public
    procedure Load;
    property OnDone: TNotifyEvent read FOnDone write FOnDone;
  end;

procedure TLoader.Load;
begin
  Writeln('loaded');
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

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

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

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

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

## exception-escapes-native-callback

An exception leaves a stdcall or cdecl routine that Windows or another library calls; lint-all only

Windows calls CountOne. A Delphi exception that leaves it runs through code of Windows that knows nothing about it: the loop inside EnumWindows is torn, and on Win64 the program can end without a message. Return a value that stops the loop instead.

Default: OFF, warning.

**Wrong**

```pascal
unit WindowCount;

interface

function CountWindows(ALimit: Integer): Integer;

implementation

uses
  Winapi.Windows, System.SysUtils;

var
  Found: Integer;

function CountOne(AWindow: HWND; ALimit: LPARAM): BOOL; stdcall;
begin
  Inc(Found);
  if Found > ALimit then
    raise ERangeError.Create('Too many windows');
  Result := True;
end;

function CountWindows(ALimit: Integer): Integer;
begin
  Found := 0;
  EnumWindows(@CountOne, ALimit);
  Result := Found;
end;

end.
```

**Right**

```pascal
unit WindowCount;

interface

function CountWindows(ALimit: Integer): Integer;

implementation

uses
  Winapi.Windows, System.SysUtils;

var
  Found: Integer;

function CountOne(AWindow: HWND; ALimit: LPARAM): BOOL; stdcall;
begin
  Inc(Found);
  Result := Found <= ALimit;
end;

function CountWindows(ALimit: Integer): Integer;
begin
  Found := 0;
  EnumWindows(@CountOne, ALimit);
  Result := Found;
end;

end.
```

## exception-escapes-thread

Thread body has no top-level try..except -- an unhandled exception silently ends the thread

An exception that leaves Execute ends the thread without a word. The export stops in the middle, and the program looks as if all went well.

Default: OFF, warning. The code uses `System.SysUtils, System.Classes`.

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

**Delphi 5**

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.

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

Default: OFF, hint.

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

**Delphi 5**

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.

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

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

## file-read-locks-others

A file is opened with fmOpenRead and no share mode: no other program can open it meanwhile, and the line fails when another program has it open

`fmOpenRead` without a share mode opens the file for this program alone. While it is open, nobody else can open it, and the line itself fails when another program has the file open, even for reading. `fmShareDenyWrite` lets others read. `fmShareDenyNone` also reads a file that another program still writes, such as a log.

Default: ON, warning. The code uses `System.Classes, System.SysUtils`.

**Wrong**

```pascal
procedure ReadPrices(const AFile: string; AList: TStrings);
var
  Stream: TFileStream;
begin
  Stream := TFileStream.Create(AFile, fmOpenRead);
  try
    AList.LoadFromStream(Stream);
  finally
    Stream.Free;
  end;
end;
```

**Right**

```pascal
procedure ReadPrices(const AFile: string; AList: TStrings);
var
  Stream: TFileStream;
begin
  Stream := TFileStream.Create(AFile, fmOpenRead or fmShareDenyWrite);
  try
    AList.LoadFromStream(Stream);
  finally
    Stream.Free;
  end;
end;
```

## filename-compare-case

A file or path name is compared with = or \<>, which is case-sensitive although Windows file names are not (and the path form may differ by delimiter or relative parts). Compare with SameText (SameFileName where the unit is available) instead.

Windows does not distinguish upper and lower case in file names, but = does. A file named CONFIG.INI is not recognised.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
function IsSettingsFile(const APath: string): Boolean;
begin
  Result := ExtractFileName(APath) = 'config.ini';
end;
```

**Right**

```pascal
function IsSettingsFile(const APath: string): Boolean;
begin
  Result := SameText(ExtractFileName(APath), 'config.ini');
end;
```

## fillchar-args-swapped

FillChar / FillMemory arguments swapped: the byte count stands in the place of the fill value, so only as many bytes as the value says are filled, none for 0 (CWE-665). Write FillChar(Buf, SizeOf(Buf), 0).

The second argument of FillChar is the byte count and the third the fill value. Swapped, a count of zero bytes is filled and the buffer keeps its old content.

Default: ON, warning.

**Wrong**

```pascal
type
  THeader = record
    Size: Integer;
    Flags: Integer;
  end;

procedure ResetHeader(var AHeader: THeader);
begin
  FillChar(AHeader, 0, SizeOf(AHeader));
end;
```

**Right**

```pascal
type
  THeader = record
    Size: Integer;
    Flags: Integer;
  end;

procedure ResetHeader(var AHeader: THeader);
begin
  FillChar(AHeader, SizeOf(AHeader), 0);
end;
```

## findcomponent-name-not-on-form

FindComponent gets the name of a component that is not on the form: it returns nil when the program runs; lint-all only

The dividing lines went off the form in a clean-up. Their names stayed in the list, FindComponent returns nil for them, and the first click on that part of the form is an access violation.  Off by default: 13 sets of real source gave no finding; the forms of one program just after such a clean-up gave 16, all true. One program is too few to switch a rule on for everybody.

Default: OFF, warning.

**Wrong**

```pascal
unit Settings.Form;

interface

uses
  System.Classes, Vcl.Controls, Vcl.ExtCtrls, Vcl.Forms, Vcl.StdCtrls;

type
  TSettingsForm = class(TForm)
    PrinterHeading: TLabel;
    FontHeading: TLabel;
  private
    procedure ShowHeading(AHeading: TLabel);
  public
    procedure ShowPart(AIndex: Integer);
  end;

implementation

{$R *.dfm}

const
  Headings: array[0..2] of string = ('PrinterHeading', 'FontHeading', 'BorderBevel');

procedure TSettingsForm.ShowHeading(AHeading: TLabel);
begin
  AHeading.Visible := True;
end;

procedure TSettingsForm.ShowPart(AIndex: Integer);
begin
  ShowHeading(FindComponent(Headings[AIndex]) as TLabel);
end;

end.
```

```dfm
object SettingsForm: TSettingsForm
  Caption = 'Settings'
  object PrinterHeading: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    Caption = 'Printer'
  end
  object FontHeading: TLabel
    Left = 8
    Top = 40
    Width = 60
    Height = 13
    Caption = 'Font'
  end
end
```

**Right**

```pascal
unit Settings.Form;

interface

uses
  System.Classes, Vcl.Controls, Vcl.ExtCtrls, Vcl.Forms, Vcl.StdCtrls;

type
  TSettingsForm = class(TForm)
    PrinterHeading: TLabel;
    FontHeading: TLabel;
  private
    procedure ShowHeading(AHeading: TLabel);
  public
    procedure ShowPart(AIndex: Integer);
  end;

implementation

{$R *.dfm}

const
  Headings: array[0..1] of string = ('PrinterHeading', 'FontHeading');

procedure TSettingsForm.ShowHeading(AHeading: TLabel);
begin
  AHeading.Visible := True;
end;

procedure TSettingsForm.ShowPart(AIndex: Integer);
begin
  ShowHeading(FindComponent(Headings[AIndex]) as TLabel);
end;

end.
```

```dfm
object SettingsForm: TSettingsForm
  Caption = 'Settings'
  object PrinterHeading: TLabel
    Left = 8
    Top = 8
    Width = 60
    Height = 13
    Caption = 'Printer'
  end
  object FontHeading: TLabel
    Left = 8
    Top = 40
    Width = 60
    Height = 13
    Caption = 'Font'
  end
end
```

## first-char-address

@S\[1] on a string fails for an empty string (range check error under {$R+}, garbage without). Use PChar(S) or Pointer(S) and guard the empty case.

An empty string has no first character. @AText[1] then raises a range error, or passes a bad address when range checking is off.

Default: OFF, warning.

**Wrong**

```pascal
function TextStart(const AText: string): PChar;
begin
  Result := @AText[1];
end;
```

**Right**

```pascal
function TextStart(const AText: string): PChar;
begin
  Result := PChar(AText);
end;
```

## fixed-array-counter-unchecked

Step counter or copy of a count indexes a fixed-size array with no capacity check on any path -- the append overruns once the input outgrows the array

Nothing stops the counter at the size of the array. The 101st value overwrites the memory behind it.

Default: OFF, warning.

**Wrong**

```pascal
type
  TLog = class
  private
    FItems: array[0..99] of Integer;
  public
    procedure Load(const AValues: TArray<Integer>);
  end;

procedure TLog.Load(const AValues: TArray<Integer>);
var
  Count: Integer;
  Value: Integer;
begin
  Count := 0;
  for Value in AValues do
  begin
    FItems[Count] := Value;
    Inc(Count);
  end;
end;
```

**Right**

```pascal
type
  TLog = class
  private
    FItems: array[0..99] of Integer;
  public
    procedure Load(const AValues: TArray<Integer>);
  end;

procedure TLog.Load(const AValues: TArray<Integer>);
var
  Count: Integer;
  Value: Integer;
begin
  Count := 0;
  for Value in AValues do
  begin
    if Count > High(FItems) then
      Break;
    FItems[Count] := Value;
    Inc(Count);
  end;
end;
```

**Delphi 5**

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array. TArray came with Delphi 2009. In older versions declare the type: `type TValues = array of Integer`, with the element type that you need.

## float-equality-comparison

Floating-point value compared with =

Most decimal fractions have no exact binary form. Two amounts that print the same can differ in the last bit, and = returns False.

Default: OFF, warning. The code uses `System.Math`.

**Wrong**

```pascal
function IsPaidInFull(const APaid, ATotal: Double): Boolean;
begin
  if APaid = ATotal then
    Exit(True);
  Result := False;
end;
```

**Right**

```pascal
function IsPaidInFull(const APaid, ATotal: Double): Boolean;
begin
  Result := SameValue(APaid, ATotal, 0.005);
end;
```

**Delphi 5**

SameValue came with Delphi 6. In Delphi 5 write `Abs(A - B) < 0.000001`, with a limit that fits your values.

## float-loop-counter

A while / repeat loop that counts with a floating-point variable and a step with no exact binary value (0.1)

0.1 has no exact binary value, so the steps add up to a little more or less than planned. The loop runs once too often or misses the last value.

Default: ON, warning.

**Wrong**

```pascal
procedure PrintSteps;
var
  X: Double;
begin
  X := 0;
  while X < 1 do
  begin
    Writeln(X:0:1);
    X := X + 0.1;
  end;
end;
```

**Right**

```pascal
procedure PrintSteps;
var
  I: Integer;
begin
  for I := 0 to 9 do
    Writeln(I / 10:0:1);
end;
```

## for-bound-modified-in-body

For-loop bound or counter variable is modified in the body -- Delphi evaluates the bound once, so the change has no effect

Delphi computes the end of a for loop once, before the first pass. Raising the bound inside the loop adds no passes, so the appended items are never handled.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure ExpandQueue(AQueue: TStrings);
var
  I, Last: Integer;
begin
  Last := AQueue.Count - 1;
  for I := 0 to Last do
    if AQueue[I].EndsWith('/') then
    begin
      AQueue.Add(AQueue[I] + 'index');
      Last := Last + 1;
    end;
end;
```

**Right**

```pascal
procedure ExpandQueue(AQueue: TStrings);
var
  I: Integer;
begin
  I := 0;
  while I < AQueue.Count do
  begin
    if AQueue[I].EndsWith('/') then
      AQueue.Add(AQueue[I] + 'index');
    Inc(I);
  end;
end;
```

## for-reversed-bounds

Ascending 'to' loop whose start is not below its end (for I := Count - 1 to 0, for I := 10 to 1) -- the body runs zero times or once; 'downto' was meant. OFF by default.

An ascending loop from a high value to zero does not run at all. downto was meant.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure RemoveAll(AList: TStrings);
var
  I: Integer;
begin
  for I := AList.Count - 1 to 0 do
    AList.Delete(I);
end;
```

**Right**

```pascal
procedure RemoveAll(AList: TStrings);
var
  I: Integer;
begin
  for I := AList.Count - 1 downto 0 do
    AList.Delete(I);
end;
```

## form-access-before-create

The creation code of an auto-created form or data module reads the global variable of a module the .dpr creates later -- it is still nil

The other form is created after this one. Its variable is still nil, and the program stops at start.

Default: ON, warning.

**Wrong**

```pascal
program Demo;

uses
  Vcl.Forms,
  Main in 'Main.pas' {FormMain},
  Data in 'Data.pas' {DataForm};

begin
  Application.CreateForm(TFormMain, FormMain);
  Application.CreateForm(TDataForm, DataForm);
  Application.Run;
end.
```

```pascal
unit Main;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TFormMain = class(TForm)
    procedure FormCreate(Sender: TObject);
    procedure FormClick(Sender: TObject);
  end;

var
  FormMain: TFormMain;

implementation

{$R *.dfm}

uses
  Data;

procedure TFormMain.FormCreate(Sender: TObject);
begin
  Caption := DataForm.Caption;
end;

procedure TFormMain.FormClick(Sender: TObject);
begin
  DataForm.Prepare;
  DataForm.Show;
end;

end.
```

```dfm
object FormMain: TFormMain
  OnClick = FormClick
  OnCreate = FormCreate
end
```

```pascal
unit Data;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TDataForm = class(TForm)
  public
    procedure Prepare;
  end;

var
  DataForm: TDataForm;

implementation

{$R *.dfm}

procedure TDataForm.Prepare;
begin
  Tag := 1;
end;

end.
```

```dfm
object DataForm: TDataForm
end
```

**Right**

```pascal
program Demo;

uses
  Vcl.Forms,
  Main in 'Main.pas' {FormMain},
  Data in 'Data.pas' {DataForm};

begin
  Application.CreateForm(TFormMain, FormMain);
  Application.CreateForm(TDataForm, DataForm);
  Application.Run;
end.
```

```pascal
unit Main;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TFormMain = class(TForm)
    procedure FormCreate(Sender: TObject);
    procedure FormClick(Sender: TObject);
  end;

var
  FormMain: TFormMain;

implementation

{$R *.dfm}

uses
  Data;

procedure TFormMain.FormCreate(Sender: TObject);
begin
  Caption := 'Start';
end;

procedure TFormMain.FormClick(Sender: TObject);
begin
  DataForm.Prepare;
  DataForm.Show;
end;

end.
```

```dfm
object FormMain: TFormMain
  OnClick = FormClick
  OnCreate = FormCreate
end
```

```pascal
unit Data;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TDataForm = class(TForm)
  public
    procedure Prepare;
  end;

var
  DataForm: TDataForm;

implementation

{$R *.dfm}

procedure TDataForm.Prepare;
begin
  Tag := 1;
end;

end.
```

```dfm
object DataForm: TDataForm
end
```

## form-autocreate-and-manual

The .dpr auto-creates a form and the code also assigns a new instance to the same global variable -- the first instance is orphaned

The form created at start is lost when the variable is assigned again. It stays in memory, and two forms exist.

Default: ON, warning.

**Wrong**

```pascal
program Demo;

uses
  Vcl.Forms,
  Main in 'Main.pas' {FormMain},
  Data in 'Data.pas' {DataForm};

begin
  Application.CreateForm(TFormMain, FormMain);
  Application.CreateForm(TDataForm, DataForm);
  Application.Run;
end.
```

```pascal
unit Main;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TFormMain = class(TForm)
    procedure FormClick(Sender: TObject);
  end;

var
  FormMain: TFormMain;

implementation

{$R *.dfm}

uses
  Data;

procedure TFormMain.FormClick(Sender: TObject);
begin
  DataForm := TDataForm.Create(Application);
  DataForm.Prepare;
  DataForm.Show;
end;

end.
```

```dfm
object FormMain: TFormMain
  OnClick = FormClick
end
```

```pascal
unit Data;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TDataForm = class(TForm)
  public
    procedure Prepare;
  end;

var
  DataForm: TDataForm;

implementation

{$R *.dfm}

procedure TDataForm.Prepare;
begin
  Tag := 1;
end;

end.
```

```dfm
object DataForm: TDataForm
end
```

**Right**

```pascal
program Demo;

uses
  Vcl.Forms,
  Main in 'Main.pas' {FormMain},
  Data in 'Data.pas' {DataForm};

begin
  Application.CreateForm(TFormMain, FormMain);
  Application.CreateForm(TDataForm, DataForm);
  Application.Run;
end.
```

```pascal
unit Main;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TFormMain = class(TForm)
    procedure FormClick(Sender: TObject);
  end;

var
  FormMain: TFormMain;

implementation

{$R *.dfm}

uses
  Data;

procedure TFormMain.FormClick(Sender: TObject);
begin
  DataForm.Prepare;
  DataForm.Show;
end;

end.
```

```dfm
object FormMain: TFormMain
  OnClick = FormClick
end
```

```pascal
unit Data;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TDataForm = class(TForm)
  public
    procedure Prepare;
  end;

var
  DataForm: TDataForm;

implementation

{$R *.dfm}

procedure TDataForm.Prepare;
begin
  Tag := 1;
end;

end.
```

```dfm
object DataForm: TDataForm
end
```

## form-field-type-mismatch

A published form field is declared with a class the form file's object of that name is not -- the field holds an object of another class

The form file creates an object of one class and the field claims another. Calls through the field reach the wrong object.

Default: ON, warning.

**Wrong**

```pascal
unit Ex_form_field_type_mismatch;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TNameEdit = class(TEdit)
  end;
  TPriceEdit = class(TEdit)
  end;

  TSearch = class(TForm)
    edtCode: TPriceEdit;
  end;

var
  Search: TSearch;

implementation

{$R *.dfm}

end.
```

```dfm
object Search: TSearch
  object edtCode: TNameEdit
  end
end
```

**Right**

```pascal
unit Ex_form_field_type_mismatch;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TNameEdit = class(TEdit)
  end;
  TPriceEdit = class(TEdit)
  end;

  TSearch = class(TForm)
    edtCode: TNameEdit;
  end;

var
  Search: TSearch;

implementation

{$R *.dfm}

end.
```

```dfm
object Search: TSearch
  object edtCode: TNameEdit
  end
end
```

## form-field-without-object

A published field of the form class has no object of that name in the form file -- it stays nil after the form loads

Nothing assigns the field when the form loads. The first access through it raises an access violation.

Default: ON, warning.

**Wrong**

```pascal
unit Ex_form_field_without_object;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearch = class(TForm)
    lblHint: TLabel;
  end;

var
  Search: TSearch;

implementation

{$R *.dfm}

end.
```

```dfm
object Search: TSearch
end
```

**Right**

```pascal
unit Ex_form_field_without_object;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearch = class(TForm)
    lblHint: TLabel;
  end;

var
  Search: TSearch;

implementation

{$R *.dfm}

end.
```

```dfm
object Search: TSearch
  object lblHint: TLabel
  end
end
```

## form-object-without-field

An object of the form file has no field in the form class -- code cannot reach it by name and the designer re-adds the field

Code cannot use the object by name, and the designer offers to add the field again each time the form is opened.

Default: OFF, hint.

**Wrong**

```pascal
unit Ex_form_object_without_field;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearch = class(TForm)
  end;

var
  Search: TSearch;

implementation

{$R *.dfm}

end.
```

```dfm
object Search: TSearch
  object lblHint: TLabel
  end
end
```

**Right**

```pascal
unit Ex_form_object_without_field;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearch = class(TForm)
    lblHint: TLabel;
  end;

var
  Search: TSearch;

implementation

{$R *.dfm}

end.
```

```dfm
object Search: TSearch
  object lblHint: TLabel
  end
end
```

## form-resource-missing

The unit declares the class of its form file but includes no form resource ({$R \*.dfm}) -- creating the form raises EResNotFound

Without the resource line the form file is not linked in. Creating the form raises EResNotFound.

Default: ON, warning.

**Wrong**

```pascal
unit Ex_form_resource_missing;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearch = class(TForm)
  end;

var
  Search: TSearch;

implementation

end.
```

```dfm
object Search: TSearch
end
```

**Right**

```pascal
unit Ex_form_resource_missing;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearch = class(TForm)
  end;

var
  Search: TSearch;

implementation

{$R *.dfm}

end.
```

```dfm
object Search: TSearch
end
```

## format-argument-count

Format() argument count does not match the specifiers

The compiler does not check Format. A missing argument raises EConvertError when the line runs, often only in an error path that was never tested.

Default: ON, error. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
function Summary(ALines: TStrings): string;
begin
  Result := Format('%d lines, first: %s', [ALines.Count]);
end;
```

**Right**

```pascal
function Summary(ALines: TStrings): string;
begin
  Result := Format('%d lines, first: %s', [ALines.Count, ALines[0]]);
end;
```

## format-specifier-invalid

A % in a Format text that begins no conversion: '100% of %s' gives '100' without an error, '%q' raises EConvertError

The compiler does not check the format text. Format ends it at a % that begins no conversion, here the last one, without an error; a letter that is no conversion, as in '%q', raises EConvertError.

Default: OFF, error. The code uses `System.SysUtils`.

**Wrong**

```pascal
function Share(APercent: Integer): string;
begin
  Result := Format('%d%', [APercent]);
end;
```

**Right**

```pascal
function Share(APercent: Integer): string;
begin
  Result := Format('%d%%', [APercent]);
end;
```

## format-specifier-type-mismatch

Format() specifier type does not match the literal argument

%d takes a number, and '3' in quotes is a text. The compiler does not look into the string, so Format raises an exception when the line runs.

Default: ON, error. The code uses `System.SysUtils`.

**Wrong**

```pascal
function ShopsText(const ACity: string): string;
begin
  Result := Format('%s has %d shops', [ACity, '3']);
end;
```

**Right**

```pascal
function ShopsText(const ACity: string): string;
begin
  Result := Format('%s has %d shops', [ACity, 3]);
end;
```

## format-string-not-formatted

Format string has no '%' specifier -- nothing is formatted; use the string directly or add the missing specifier.

Without a placeholder Format drops the arguments. The user sees the text and never the value that was meant to be in it.

Default: ON, info. The code uses `System.SysUtils`.

**Wrong**

```pascal
function MissingMessage(const AFileName: string): string;
begin
  Result := Format('File not found', [AFileName]);
end;
```

**Right**

```pascal
function MissingMessage(const AFileName: string): string;
begin
  Result := Format('File not found: %s', [AFileName]);
end;
```

## full-evaluation-defeats-guard

Under $B+ the right side of and / or runs even when the left side was meant to protect it

With complete Boolean evaluation both sides run. The nil check no longer protects the access beside it.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
{$B+}
function HasItems(AList: TStrings): Boolean;
begin
  Result := (AList <> nil) and (AList.Count > 0);
end;
```

**Right**

```pascal
{$B-}
function HasItems(AList: TStrings): Boolean;
begin
  Result := (AList <> nil) and (AList.Count > 0);
end;
```

## function-name-reads-itself

A function that assigns its own name reads it back: this is a recursive call, not the result

On the right side of an assignment the function name can mean a call of the function. It then calls itself instead of reading the value built so far.

Default: ON, warning.

**Wrong**

```pascal
function NextDepth: Integer;
begin
  NextDepth := 1;
  NextDepth := NextDepth + 1;
end;
```

**Right**

```pascal
function NextDepth: Integer;
begin
  Result := 1;
  Result := Result + 1;
end;
```

## getlasterror-after-other-call

GetLastError or RaiseLastOSError in the failure path of a Win32 call, after another call that may have replaced the code (CloseHandle, ShowMessage, a logging routine): the wrong error is reported. Store GetLastError directly after the call that failed. Needs --db to judge the project's own routines

Every API call may replace the last error code. After CloseHandle the message reports the wrong error, often "completed successfully".

Default: ON, warning. The code uses `Winapi.Windows, System.SysUtils`.

**Wrong**

```pascal
procedure ReadHeader(const AFileName: string; var ABuffer: array of Byte);
var
  H: THandle;
  Count: DWORD;
begin
  H := CreateFile(PChar(AFileName), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  if H = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  if not ReadFile(H, ABuffer[0], Length(ABuffer), Count, nil) then
  begin
    CloseHandle(H);
    RaiseLastOSError;
  end;
  CloseHandle(H);
end;
```

**Right**

```pascal
procedure ReadHeader(const AFileName: string; var ABuffer: array of Byte);
var
  H: THandle;
  Count: DWORD;
begin
  H := CreateFile(PChar(AFileName), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  if H = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
    if not ReadFile(H, ABuffer[0], Length(ABuffer), Count, nil) then
      RaiseLastOSError;
  finally
    CloseHandle(H);
  end;
end;
```

**Delphi 5**

RaiseLastOSError came with Delphi 6. In Delphi 5 the routine is RaiseLastWin32Error.

## global-form-variable

Unit-level global variable of the form class type -- potential leak

A form variable at unit level invites every unit to use the one instance. It stays behind after the form is freed, and nothing says who has to free it.

Default: OFF, warning. The code uses `Vcl.Forms`.

**Wrong**

```pascal
unit Ex_global_form_variable;

interface

uses
  Vcl.Forms;

type
  TFormOptions = class(TForm)
  end;

var
  OptionsForm: TFormOptions;

implementation

{$R *.dfm}

end.
```

```dfm
object FormOptions: TFormOptions
end
```

**Right**

```pascal
unit Ex_global_form_variable;

interface

uses
  Vcl.Forms;

type
  TFormOptions = class(TForm)
  end;

procedure ShowOptions;

implementation

{$R *.dfm}

procedure ShowOptions;
var
  Form: TFormOptions;
begin
  Form := TFormOptions.Create(nil);
  try
    Form.ShowModal;
  finally
    Form.Free;
  end;
end;

end.
```

```dfm
object FormOptions: TFormOptions
end
```

## global-formatsettings-modified

The process-wide FormatSettings (or one of the deprecated global format variables) is assigned: every thread and every later conversion sees the change. Keep a local TFormatSettings (TFormatSettings.Create / TFormatSettings.Invariant) and pass it to the conversion instead.

FormatSettings is shared by the whole process. Changing it for one export changes the dates and numbers shown everywhere else, also in other threads.

Default: OFF, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
function ExportValue(const AValue: Double): string;
begin
  FormatSettings.DecimalSeparator := '.';
  Result := FloatToStr(AValue);
end;
```

**Right**

```pascal
function ExportValue(const AValue: Double): string;
var
  Settings: TFormatSettings;
begin
  Settings := TFormatSettings.Invariant;
  Result := FloatToStr(AValue, Settings);
end;
```

**Delphi 5**

TFormatSettings came with Delphi 7. In Delphi 5 convert with the process settings and replace the separator in the result string.

## guid-on-generic-interface

Generic interface carries a GUID -- all instantiations share it, so Supports / QueryInterface cannot tell them apart; drop the GUID or put it on a non-generic base interface.

All instantiations of a generic interface get the same GUID. Supports cannot tell a validator of strings from one of numbers and returns the wrong one.

Default: ON, warning.

**Wrong**

```pascal
type
  IValidator<T> = interface
    ['{8C0F4B2A-1D53-4E7B-9C64-2A7E5B3F1D90}']
    function IsValid(const AValue: T): Boolean;
  end;
```

**Right**

```pascal
type
  IValidator<T> = interface
    function IsValid(const AValue: T): Boolean;
  end;
```

## handle-tested-wrongly

The result of a handle function is tested against the wrong value: CreateFile fails with INVALID\_HANDLE\_VALUE and not with 0, CreateMutex with 0 and not with INVALID\_HANDLE\_VALUE

Windows has two ways to say that a handle function failed. CreateFile and FindFirstFile return INVALID_HANDLE_VALUE, which is -1. CreateMutex, CreateEvent, OpenProcess and LoadLibrary return 0. A test for the other value never sees the failure, and the program works on with a handle that is none. Off by default: 9 findings in 23 code bases, all of them right, too few for a figure.

Default: OFF, warning. The code uses `Winapi.Windows`.

**Wrong**

```pascal
function CanRead(const AFile: string): Boolean;
var
  Handle: THandle;
begin
  Handle := CreateFile(PChar(AFile), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  Result := Handle <> 0;
  if Result then
    CloseHandle(Handle);
end;
```

**Right**

```pascal
function CanRead(const AFile: string): Boolean;
var
  Handle: THandle;
begin
  Handle := CreateFile(PChar(AFile), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  Result := Handle <> INVALID_HANDLE_VALUE;
  if Result then
    CloseHandle(Handle);
end;
```

## handler-type-never-raised

Exception handler for a project type that nothing raises or builds

The handler names an exception that no code raises. The special treatment never happens, and the real failure takes another path.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
type
  EStockEmpty = class(Exception);

procedure TakeItem(var AStock: Integer);
begin
  if AStock = 0 then
    raise EAbort.Create('No stock');
  Dec(AStock);
end;

procedure Order(var AStock: Integer);
begin
  try
    TakeItem(AStock);
  except
    on EStockEmpty do
      AStock := 10;
  end;
end;
```

**Right**

```pascal
type
  EStockEmpty = class(Exception);

procedure TakeItem(var AStock: Integer);
begin
  if AStock = 0 then
    raise EStockEmpty.Create('No stock');
  Dec(AStock);
end;

procedure Order(var AStock: Integer);
begin
  try
    TakeItem(AStock);
  except
    on EStockEmpty do
      AStock := 10;
  end;
end;
```

## hides-ancestor-virtual

Method has the same name as an ancestor virtual method but is neither override nor reintroduce -- the ancestor method is hidden; ancestors outside the project index are read from the platform library (1.68)

Without override the method does not replace the virtual one. A call through the base class still runs the old code.

Default: ON, warning.

**Wrong**

```pascal
type
  TShape = class
  public
    function Area: Double; virtual;
  end;

  TSquare = class(TShape)
  protected
    FSide: Double;
  public
    function Area: Double;
  end;

function TShape.Area: Double;
begin
  Result := 0;
end;

function TSquare.Area: Double;
begin
  Result := FSide * FSide;
end;
```

**Right**

```pascal
type
  TShape = class
  public
    function Area: Double; virtual;
  end;

  TSquare = class(TShape)
  protected
    FSide: Double;
  public
    function Area: Double; override;
  end;

function TShape.Area: Double;
begin
  Result := 0;
end;

function TSquare.Area: Double;
begin
  Result := FSide * FSide;
end;
```

## hides-rtl-name

Declaration named like a routine, type or constant of the System unit hides it

A declaration with the name of a System routine hides it. Code further down calls the new one and looks as if it called the standard one.

Default: OFF, warning.

**Wrong**

```pascal
function Copy(const AText: string): string;
begin
  Result := AText;
end;
```

**Right**

```pascal
function CopyText(const AText: string): string;
begin
  Result := AText;
end;
```

## hresult-tested-wrongly

An HRESULT cast to a Boolean (success reads as False), Failed / Succeeded given GetLastError (a Win32 code is never negative), or CoInitialize / CoInitializeEx / OleInitialize compared with S\_OK (S\_FALSE is a success too). Other comparisons with S\_OK are not reported

S_OK is 0, so a Boolean cast reads success as False. The program reports an error exactly when the call worked.

Default: ON, warning. The code uses `Winapi.Windows, Winapi.ActiveX`.

**Wrong**

```pascal
function ComReady: Boolean;
begin
  Result := Boolean(CoInitialize(nil));
end;
```

**Right**

```pascal
function ComReady: Boolean;
begin
  Result := Succeeded(CoInitialize(nil));
end;
```

## ifthen-both-branches

IfThen() evaluates both branches whatever the condition is: a call in a branch always runs, and an access that the condition should guard runs too. Use if/then/else instead.

IfThen is a function, so both values are computed before it chooses. With an empty array the division runs anyway and raises.

Default: ON, warning. The code uses `System.Math`.

**Wrong**

```pascal
function Share(ATotal, ACount: Integer): Integer;
begin
  Result := IfThen(ACount = 0, 0, ATotal div ACount);
end;
```

**Right**

```pascal
function Share(ATotal, ACount: Integer): Integer;
begin
  Result := 0;
  if ACount <> 0 then
    Result := ATotal div ACount;
end;
```

## ignored-must-use-result

The result of this call is its error report (False / 0 on failure) and is discarded -- test it, or raise via Win32Check / RaiseLastOSError.

DeleteFile reports failure only through its result. Ignored, the program goes on as if the old file were gone.

Default: OFF, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
procedure RemoveOldLog(const AFileName: string);
begin
  DeleteFile(AFileName);
end;
```

**Right**

```pascal
procedure RemoveOldLog(const AFileName: string);
begin
  if not DeleteFile(AFileName) then
    RaiseLastOSError;
end;
```

**Delphi 5**

RaiseLastOSError came with Delphi 6. In Delphi 5 the routine is RaiseLastWin32Error.

## implicit-ansi-string-conversion

A variable declared string / UnicodeString assigned to a name declared AnsiString / RawByteString / ShortString, or passed to such a value / const parameter of a routine of the same unit: the compiler converts to the ANSI code page and every character the page lacks becomes '?'. Needs --db; declared types only (bare identifiers, no inference); explicit casts are unicode-to-ansi-cast. Convert explicitly (UTF8Encode, TEncoding) or use one string type

The assignment converts to the code page of the machine. Characters outside it are replaced by question marks.

Default: OFF, warning.

**Wrong**

```pascal
procedure Store(const AName: string);
var
  Field: AnsiString;
begin
  Field := AName;
  Writeln(Field);
end;
```

**Right**

```pascal
procedure Store(const AName: string);
var
  Field: UTF8String;
begin
  Field := UTF8String(AName);
  Writeln(string(Field));
end;
```

## inconsistent-lock-protection

A field written inside a TCriticalSection Enter / Leave (Acquire / Release) or TMonitor.Enter / Exit region in one method and written outside any such region in another method of the same class (per unit; constructors, destructors, AfterConstruction and BeforeDestruction not counted). Needs --db. Take the same lock on every write

The field is protected in one method only. The other writes it while a thread is inside the lock.

Default: OFF, warning. The code uses `System.SyncObjs`.

**Wrong**

```pascal
type
  THits = class
  private
    FLock: TCriticalSection;
    FCount: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add;
    procedure Reset;
  end;

constructor THits.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor THits.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure THits.Add;
begin
  FLock.Enter;
  try
    Inc(FCount);
  finally
    FLock.Leave;
  end;
end;

procedure THits.Reset;
begin
  FCount := 0;
end;
```

**Right**

```pascal
type
  THits = class
  private
    FLock: TCriticalSection;
    FCount: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add;
    procedure Reset;
  end;

constructor THits.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor THits.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure THits.Add;
begin
  FLock.Enter;
  try
    Inc(FCount);
  finally
    FLock.Leave;
  end;
end;

procedure THits.Reset;
begin
  FLock.Enter;
  try
    FCount := 0;
  finally
    FLock.Leave;
  end;
end;
```

## index-before-bounds-check

The element access comes before the test that bounds its index in this and/or chain -- put the bound test first (it short-circuits left to right).

The element is read before the index is tested. At the end of the array the test comes too late.

Default: OFF, warning.

**Wrong**

```pascal
function IsZeroAt(const AValues: TArray<Integer>; AIndex: Integer): Boolean;
begin
  Result := (AValues[AIndex] = 0) and (AIndex < Length(AValues));
end;
```

**Right**

```pascal
function IsZeroAt(const AValues: TArray<Integer>; AIndex: Integer): Boolean;
begin
  Result := (AIndex < Length(AValues)) and (AValues[AIndex] = 0);
end;
```

**Delphi 5**

TArray came with Delphi 2009. In older versions declare the type: `type TValues = array of Integer`, with the element type that you need.

## index-check-admits-count

An index check that lets the count itself through (`if I > L.Count then Exit`) before L\[I]: the last index is Count - 1

The entries of a list are numbered from 0 to `Count - 1`. A check with `> Count` looks right and stops every index but one: `Count` itself. The next line then fails with exactly this index, with an exception of the list, or for a dynamic array with whatever stands in memory behind it.

Default: ON, warning. The code uses `System.Classes, System.SysUtils`.

**Wrong**

```pascal
function CustomerName(ANames: TStrings; AIndex: Integer): string;
begin
  if (AIndex < 0) or (AIndex > ANames.Count) then
    raise ERangeError.Create('No such customer');
  Result := ANames[AIndex];
end;
```

**Right**

```pascal
function CustomerName(ANames: TStrings; AIndex: Integer): string;
begin
  if (AIndex < 0) or (AIndex >= ANames.Count) then
    raise ERangeError.Create('No such customer');
  Result := ANames[AIndex];
end;
```

## index-possibly-out-of-range

Array index not proven within the array's range on both sides (proof-failure sweep, OFF from 2.4: enable for an audit) -- ERangeError is only the last resort

Nothing shows that the index lies inside the array. A wrong value from a caller reads other memory or raises.

Default: OFF, warning.

**Wrong**

```pascal
function DayName(ADay: Integer): string;
const
  NAMES: array[0..2] of string = ('Mon', 'Tue', 'Wed');
begin
  Result := NAMES[ADay];
end;
```

**Right**

```pascal
function DayName(ADay: Integer): string;
const
  NAMES: array[0..2] of string = ('Mon', 'Tue', 'Wed');
begin
  if ADay < Low(NAMES) then
    Exit('');
  if ADay > High(NAMES) then
    Exit('');
  Result := NAMES[ADay];
end;
```

**Delphi 5**

Exit with a value came with Delphi 2009. In older versions write `Result := ...; Exit;`.

## indexof-result-unchecked

IndexOf/Pos result used directly as an index -- it is -1 (0 for Pos) when the item is absent; store it and test it first.

IndexOf returns -1 when the item is missing. Using it as an index then raises a list error that does not say what was looked for.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
function ValueAfter(AList: TStrings; const AKey: string): string;
begin
  Result := AList[AList.IndexOf(AKey)];
end;
```

**Right**

```pascal
function ValueAfter(AList: TStrings; const AKey: string): string;
var
  I: Integer;
begin
  I := AList.IndexOf(AKey);
  Result := '';
  if I >= 0 then
    Result := AList[I];
end;
```

## indexof-skips-first

IndexOf of a list compared with > 0: the first entry has the index 0 and counts as not found

`IndexOf` of a list returns 0 for the first entry and -1 for none. `> 0` finds every entry but the first. `Pos` is different: it counts from 1 and returns 0 for none, and that is where the habit comes from. Off by default: 4 findings in 23 code bases, all of them right, too few for a figure.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
function IsBlocked(const ABlocked: TStrings; const AUser: string): Boolean;
begin
  Result := ABlocked.IndexOf(AUser) > 0;
end;
```

**Right**

```pascal
function IsBlocked(const ABlocked: TStrings; const AUser: string): Boolean;
begin
  Result := ABlocked.IndexOf(AUser) >= 0;
end;
```

## infinite-loop-no-exit

Loop with a constant-true condition has no Exit/Break/raise -- it can never terminate

Nothing leaves the loop, so the routine never returns and one processor core runs at full load.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure Drain(AQueue: TStrings);
begin
  while True do
    if AQueue.Count > 0 then
      AQueue.Delete(0);
end;
```

**Right**

```pascal
procedure Drain(AQueue: TStrings);
begin
  while AQueue.Count > 0 do
    AQueue.Delete(0);
end;
```

## inherited-called-twice

The same inherited routine is called twice as a statement on one path of a method

The base method runs twice. What it adds, sends or counts is then done twice.

Default: ON, warning.

**Wrong**

```pascal
type
  TBase = class
  protected
    FSaves: Integer;
  public
    procedure Save; virtual;
  end;

  TOrder = class(TBase)
  protected
    FDirty: Boolean;
  public
    procedure Save; override;
  end;

procedure TBase.Save;
begin
  Inc(FSaves);
end;

procedure TOrder.Save;
begin
  inherited Save;
  FDirty := False;
  inherited Save;
end;
```

**Right**

```pascal
type
  TBase = class
  protected
    FSaves: Integer;
  public
    procedure Save; virtual;
  end;

  TOrder = class(TBase)
  protected
    FDirty: Boolean;
  public
    procedure Save; override;
  end;

procedure TBase.Save;
begin
  Inc(FSaves);
end;

procedure TOrder.Save;
begin
  inherited Save;
  FDirty := False;
end;
```

## inherited-form-handler-without-inherited

An inherited form re-declares an event handler of its ancestor form under the same name without calling inherited -- the ancestor's handler no longer runs

The new method replaces the handler of the ancestor form. What the ancestor prepared no longer happens.

Default: ON, warning.

**Wrong**

```pascal
unit ChildView;

interface

uses
  System.Classes, Vcl.Forms, BaseView;

type
  TChildForm = class(TBaseForm)
    procedure FormCreate(Sender: TObject);
  end;

var
  ChildForm: TChildForm;

implementation

{$R *.dfm}

procedure TChildForm.FormCreate(Sender: TObject);
begin
  Color := 0;
end;

end.
```

```dfm
inherited ChildForm: TChildForm
  OnCreate = FormCreate
end
```

```pascal
unit BaseView;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TBaseForm = class(TForm)
    procedure FormCreate(Sender: TObject);
  end;

var
  BaseForm: TBaseForm;

implementation

{$R *.dfm}

procedure TBaseForm.FormCreate(Sender: TObject);
begin
  Caption := 'ready';
end;

end.
```

```dfm
object BaseForm: TBaseForm
  OnCreate = FormCreate
end
```

**Right**

```pascal
unit ChildView;

interface

uses
  System.Classes, Vcl.Forms, BaseView;

type
  TChildForm = class(TBaseForm)
    procedure FormCreate(Sender: TObject);
  end;

var
  ChildForm: TChildForm;

implementation

{$R *.dfm}

procedure TChildForm.FormCreate(Sender: TObject);
begin
  inherited;
  Color := 0;
end;

end.
```

```dfm
inherited ChildForm: TChildForm
  OnCreate = FormCreate
end
```

```pascal
unit BaseView;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TBaseForm = class(TForm)
    procedure FormCreate(Sender: TObject);
  end;

var
  BaseForm: TBaseForm;

implementation

{$R *.dfm}

procedure TBaseForm.FormCreate(Sender: TObject);
begin
  Caption := 'ready';
end;

end.
```

```dfm
object BaseForm: TBaseForm
  OnCreate = FormCreate
end
```

## inherited-order

Destructor calls inherited before freeing its members

The base destructor runs first and takes apart what the members may still need. They are freed on a half destroyed object.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TModel = class(TComponent)
  private
    FItems: TStringList;
  public
    destructor Destroy; override;
  end;

destructor TModel.Destroy;
begin
  inherited;
  FItems.Free;
end;
```

**Right**

```pascal
type
  TModel = class(TComponent)
  private
    FItems: TStringList;
  public
    destructor Destroy; override;
  end;

destructor TModel.Destroy;
begin
  FItems.Free;
  inherited;
end;
```

## inherited-without-ancestor

inherited in a method no ancestor declares

No ancestor has this method, so inherited does nothing. The reader believes that base behaviour runs here.

Default: OFF, warning.

**Wrong**

```pascal
type
  TCounter = class
  protected
    FValue: Integer;
  public
    procedure Clear;
  end;

procedure TCounter.Clear;
begin
  inherited;
  FValue := 0;
end;
```

**Right**

```pascal
type
  TCounter = class
  protected
    FValue: Integer;
  public
    procedure Clear;
  end;

procedure TCounter.Clear;
begin
  FValue := 0;
end;
```

## inherited-wrong-method

Override calls inherited of a different method

The override calls another method of the base class. The work of the base method is skipped and something else runs.

Default: OFF, warning.

**Wrong**

```pascal
type
  TBase = class
  public
    procedure Open; virtual;
    procedure Close; virtual;
  end;
  TFile2 = class(TBase)
  public
    procedure Close; override;
  end;

procedure TBase.Open;
begin
  Writeln('open');
end;

procedure TBase.Close;
begin
  Writeln('close');
end;

procedure TFile2.Close;
begin
  inherited Open;
end;
```

**Right**

```pascal
type
  TBase = class
  public
    procedure Open; virtual;
    procedure Close; virtual;
  end;
  TFile2 = class(TBase)
  public
    procedure Close; override;
  end;

procedure TBase.Open;
begin
  Writeln('open');
end;

procedure TBase.Close;
begin
  Writeln('close');
end;

procedure TFile2.Close;
begin
  inherited Close;
  Writeln('file closed');
end;
```

## inline-declaration-captured-by-anonymous

An inline var declared directly in a loop body and named inside a later anonymous method of that body that outlives the iteration (assigned, added to a collection, passed to a constructor, TThread.Queue / CreateAnonymousThread, TTask.Run or an \*Async routine): all closures share the one variable (verified on Delphi 13). A callback the callee runs at once is not reported

The closure keeps the variable, not the value of this pass. All stored procedures can see the value of the last pass.

Default: OFF, warning. The code uses `System.SysUtils, System.Generics.Collections`.

**Wrong**

```pascal
procedure Collect(AActions: TList<TProc>);
begin
  for var I := 1 to 3 do
  begin
    var Number: Integer := I;
    AActions.Add(
      procedure
      begin
        Writeln(Number);
      end);
  end;
end;
```

**Right**

```pascal
function PrintAction(ANumber: Integer): TProc;
begin
  Result :=
    procedure
    begin
      Writeln(ANumber);
    end;
end;

procedure Collect(AActions: TList<TProc>);
begin
  for var I := 1 to 3 do
    AActions.Add(PrintAction(I));
end;
```

## input-text-not-checked

StrToInt, StrToFloat or StrToDate on the text of an input control without a check: a typing mistake raises an exception; lint-all only

The user types "12 pcs" and gets "'12 pcs' is not a valid integer value". What the program had already done before that line stays half done.

Default: OFF, hint.

**Wrong**

```pascal
unit Orders.Form;

interface

uses
  System.Classes, System.SysUtils, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    CountEdit: TEdit;
    SaveButton: TButton;
    procedure SaveButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.SaveButtonClick(Sender: TObject);
begin
  Tag := StrToInt(CountEdit.Text);
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object CountEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    TabOrder = 0
  end
  object SaveButton: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'Save'
    TabOrder = 1
    OnClick = SaveButtonClick
  end
end
```

**Right**

```pascal
unit Orders.Form;

interface

uses
  System.Classes, System.SysUtils, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    CountEdit: TEdit;
    SaveButton: TButton;
    procedure SaveButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.SaveButtonClick(Sender: TObject);
var
  LCount: Integer;
begin
  if TryStrToInt(CountEdit.Text, LCount) then
    Tag := LCount
  else
    CountEdit.SetFocus;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object CountEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    TabOrder = 0
  end
  object SaveButton: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'Save'
    TabOrder = 1
    OnClick = SaveButtonClick
  end
end
```

**Delphi 5**

Delphi 5 has no TryStrToInt. Use Val(CountEdit.Text, Count, ErrorAt) and look at ErrorAt, or StrToIntDef with a value that cannot be typed.

## integer-division-to-float

Integer `div` assigned to a floating-point variable -- the fraction is lost before the assignment; use `/` if a real quotient was meant.

div drops the fraction before the value reaches the floating-point variable.

Default: ON, warning.

**Wrong**

```pascal
function Average(ASum, ACount: Integer): Double;
var
  Quotient: Double;
begin
  Quotient := ASum div ACount;
  Result := Quotient;
end;
```

**Right**

```pascal
function Average(ASum, ACount: Integer): Double;
var
  Quotient: Double;
begin
  Quotient := ASum / ACount;
  Result := Quotient;
end;
```

## interface-object-mixing-across-routines

An instance of a reference-counted class (descends from TInterfacedObject) freed through an object reference while an interface reference still counts it, with the free or the interface reference in another routine (a callee stores it in an interface field, takes it as an interface parameter, or frees it): the later \_Release touches freed memory (CWE-416). Reads the 1.69 alias facts; needs --db

The routine takes the object as an interface and releases that reference when it returns, which destroys the object. The later Free frees it again.

Default: OFF, warning.

**Wrong**

```pascal
type
  ILogger = interface
    ['{4B1F6C3E-9A52-4E17-8D2B-6F0A1C7E5B93}']
    procedure Log;
  end;
  TLogger = class(TInterfacedObject, ILogger)
    procedure Log;
  end;

procedure TLogger.Log;
begin
  Writeln('x');
end;

procedure Consume(const ALogger: ILogger);
begin
  ALogger.Log;
end;

procedure Run;
var
  Logger: TLogger;
begin
  Logger := TLogger.Create;
  try
    Consume(Logger);
  finally
    Logger.Free;
  end;
end;
```

**Right**

```pascal
type
  ILogger = interface
    ['{4B1F6C3E-9A52-4E17-8D2B-6F0A1C7E5B93}']
    procedure Log;
  end;
  TLogger = class(TInterfacedObject, ILogger)
    procedure Log;
  end;

procedure TLogger.Log;
begin
  Writeln('x');
end;

procedure Consume(const ALogger: ILogger);
begin
  ALogger.Log;
end;

procedure Run;
var
  Logger: ILogger;
begin
  Logger := TLogger.Create;
  Consume(Logger);
end;
```

## invalid-regex-literal

Regular-expression literal does not compile -- the call will raise at run time

The pattern is read at run time. An unclosed group raises an exception when the line runs.

Default: ON, warning. The code uses `System.RegularExpressions`.

**Wrong**

```pascal
function IsCode(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^([0-9]+$');
end;
```

**Right**

```pascal
function IsCode(const AText: string): Boolean;
begin
  Result := TRegEx.IsMatch(AText, '^([0-9]+)$');
end;
```

## io-in-frequent-ui-event

A paint, typing, timer or row event of a form reaches a file, the database or the network: the window stands still each time; lint-all only

The file is read once a second, in the thread that draws the window. On a slow drive typing stutters. Read in a worker thread and hand the text back.

Default: OFF, warning.

**Wrong**

```pascal
unit Shop.Status;

interface

uses
  System.SysUtils, System.Classes, Vcl.ExtCtrls, Vcl.Forms;

type
  TStatusForm = class(TForm)
    PollTimer: TTimer;
    procedure PollTimerTimer(Sender: TObject);
  strict private
    procedure ShowStatus;
  end;

implementation

{$R *.dfm}

procedure TStatusForm.ShowStatus;
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile('status.txt', TEncoding.UTF8);
    Caption := Lines.Text;
  finally
    Lines.Free;
  end;
end;

procedure TStatusForm.PollTimerTimer(Sender: TObject);
begin
  ShowStatus;
end;

end.
```

```dfm
object StatusForm: TStatusForm
  ClientHeight = 200
  ClientWidth = 300
  object PollTimer: TTimer
    Interval = 1000
    OnTimer = PollTimerTimer
  end
end
```

**Right**

```pascal
unit Shop.Status;

interface

uses
  System.SysUtils, System.Classes, Vcl.ExtCtrls, Vcl.Forms;

type
  TStatusReader = class(TThread)
  strict private
    FText: string;
  protected
    procedure Execute; override;
  public
    property Text: string read FText;
  end;

  TStatusForm = class(TForm)
    PollTimer: TTimer;
    procedure PollTimerTimer(Sender: TObject);
  strict private
    procedure ShowStatus(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TStatusReader.Execute;
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    try
      Lines.LoadFromFile('status.txt', TEncoding.UTF8);
      FText := Lines.Text;
    except
      on E: Exception do
        FText := E.Message;
    end;
  finally
    Lines.Free;
  end;
end;

procedure TStatusForm.ShowStatus(Sender: TObject);
begin
  Caption := (Sender as TStatusReader).Text;
  PollTimer.Enabled := True;
end;

procedure TStatusForm.PollTimerTimer(Sender: TObject);
var
  Reader: TStatusReader;
begin
  PollTimer.Enabled := False;
  Reader := TStatusReader.Create(True);
  Reader.FreeOnTerminate := True;
  Reader.OnTerminate := ShowStatus;
  Reader.Start;
end;

end.
```

```dfm
object StatusForm: TStatusForm
  ClientHeight = 200
  ClientWidth = 300
  object PollTimer: TTimer
    Interval = 1000
    OnTimer = PollTimerTimer
  end
end
```

**Delphi 5**

`strict private` came with Delphi 2005 and `Start` with Delphi 2010. In older versions write `private` and `Resume`, and call `LoadFromFile` without the encoding, which came with Delphi 2009.

## item-index-not-checked

Items\[ItemIndex] in an event without a look at -1: an exception when nothing is selected; lint-all only

The user presses Open before he has chosen a line and gets "List index out of bounds (-1)".  Off by default: 14 findings in 25 sets of real source are too few to judge the rule (14 read, 11 right and worth a change).

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    OrderList: TListBox;
    OpenButton: TButton;
    procedure OpenButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OpenButtonClick(Sender: TObject);
begin
  Caption := OrderList.Items[OrderList.ItemIndex];
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object OrderList: TListBox
    Left = 8
    Top = 8
    Width = 121
    Height = 97
    TabOrder = 0
  end
  object OpenButton: TButton
    Left = 8
    Top = 112
    Width = 75
    Height = 25
    Caption = 'Open'
    TabOrder = 1
    OnClick = OpenButtonClick
  end
end
```

**Right**

```pascal
unit Orders.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TOrderForm = class(TForm)
    OrderList: TListBox;
    OpenButton: TButton;
    procedure OpenButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OpenButtonClick(Sender: TObject);
begin
  if OrderList.ItemIndex >= 0 then
    Caption := OrderList.Items[OrderList.ItemIndex];
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  Position = poScreenCenter
  object OrderList: TListBox
    Left = 8
    Top = 8
    Width = 121
    Height = 97
    TabOrder = 0
  end
  object OpenButton: TButton
    Left = 8
    Top = 112
    Width = 75
    Height = 25
    Caption = 'Open'
    TabOrder = 1
    OnClick = OpenButtonClick
  end
end
```

## key-state-tested-wrongly

GetKeyState or GetAsyncKeyState compared with 0 or 1: only the sign says that the key is down, the lowest bit is something else

The sign of the result says that the key is down. The lowest bit says something else: whether the key was pressed an odd number of times. After one press and release of Shift, `GetKeyState(VK_SHIFT)` is 1, and `<> 0` still reports it as held. Off by default: 5 findings in 23 code bases, all of them right, too few for a figure.

Default: OFF, warning. The code uses `Winapi.Windows`.

**Wrong**

```pascal
function IsShiftDown: Boolean;
begin
  Result := GetKeyState(VK_SHIFT) <> 0;
end;
```

**Right**

```pascal
function IsShiftDown: Boolean;
begin
  Result := GetKeyState(VK_SHIFT) < 0;
end;
```

## large-magic-number

Integer literal -- consider naming the constant

A large number without a name does not say what it limits or where else it is used.

Default: OFF, info.

**Wrong**

```pascal
function IsTooBig(ASize: Integer): Boolean;
begin
  Result := ASize > 50000;
end;
```

**Right**

```pascal
const
  MAX_ROWS = 50000;

function IsTooBig(ASize: Integer): Boolean;
begin
  Result := ASize > MAX_ROWS;
end;
```

## length-zero-compare

Length(s) compared to 0 -- use s = '' / s \<> ''

Comparing with the empty string says what is meant. A comparison of the length with zero makes the reader translate it back.

Default: OFF, info.

**Wrong**

```pascal
function IsBlank(const AName: string): Boolean;
begin
  Result := Length(AName) = 0;
end;
```

**Right**

```pascal
function IsBlank(const AName: string): Boolean;
begin
  Result := AName = '';
end;
```

## local-time-as-instant

The local clock (Now) used as a point in time: stored in a dataset, parameter or ini file, sent in JSON, written as UTC by DateToISO8601 / DateTimeToUnix, or used for an elapsed time or a deadline across methods -- one local hour repeats when daylight saving ends. Needs --db. Use a UTC clock, or TStopwatch for a duration; the config key accepted\_time\_source names the time functions the project accepts

Local time jumps at the change to and from daylight saving time. Stored or sent, the same moment cannot be told apart.

Default: OFF, hint. The code uses `System.DateUtils, System.SysUtils`.

**Wrong**

```pascal
function Stamp: string;
begin
  Result := DateToISO8601(Now);
end;
```

**Right**

```pascal
function Stamp: string;
begin
  Result := DateToISO8601(TTimeZone.Local.ToUniversalTime(Now));
end;
```

## lock-empty-region

A lock is taken and given back at once, with nothing in between. A destructor and a pair with a comment between the calls are not reported. Needs --db

The lock is released before the work starts, so the work is not protected.

Default: OFF, warning. The code uses `System.SyncObjs`.

**Wrong**

```pascal
type
  THits = class
  private
    FLock: TCriticalSection;
    FCount: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add;
  end;

constructor THits.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor THits.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure THits.Add;
begin
  TMonitor.Enter(FLock);
  TMonitor.Exit(FLock);
  Inc(FCount);
end;
```

**Right**

```pascal
type
  THits = class
  private
    FLock: TCriticalSection;
    FCount: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add;
  end;

constructor THits.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
end;

destructor THits.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure THits.Add;
begin
  TMonitor.Enter(FLock);
  try
    Inc(FCount);
  finally
    TMonitor.Exit(FLock);
  end;
end;
```

**Delphi 5**

TMonitor came with Delphi 2009. In older versions use a TCriticalSection of the unit SyncObjs.

## lock-held-over-io

A file, a database or the network is used while a lock is held that another routine takes for work in memory: that routine waits for it; lint-all only

Every thread that asks for the number of prices waits until the file is read. On a slow network drive that takes seconds. Read the file first and hold the lock only for the assignment.

Default: OFF, warning.

**Wrong**

```pascal
unit Prices;

interface

uses
  System.SysUtils, System.Classes, System.SyncObjs;

type
  TPriceList = class
  strict private
    FLock: TCriticalSection;
    FLines: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Load(const AFileName: string);
    function Count: Integer;
  end;

implementation

constructor TPriceList.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FLines := TStringList.Create;
end;

destructor TPriceList.Destroy;
begin
  FLines.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TPriceList.Load(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    FLock.Enter;
    try
      Lines.LoadFromFile(AFileName, TEncoding.UTF8);
      FLines.Assign(Lines);
    finally
      FLock.Leave;
    end;
  finally
    Lines.Free;
  end;
end;

function TPriceList.Count: Integer;
begin
  FLock.Enter;
  try
    Result := FLines.Count;
  finally
    FLock.Leave;
  end;
end;

end.
```

**Right**

```pascal
unit Prices;

interface

uses
  System.SysUtils, System.Classes, System.SyncObjs;

type
  TPriceList = class
  strict private
    FLock: TCriticalSection;
    FLines: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Load(const AFileName: string);
    function Count: Integer;
  end;

implementation

constructor TPriceList.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FLines := TStringList.Create;
end;

destructor TPriceList.Destroy;
begin
  FLines.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TPriceList.Load(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(AFileName, TEncoding.UTF8);
    FLock.Enter;
    try
      FLines.Assign(Lines);
    finally
      FLock.Leave;
    end;
  finally
    Lines.Free;
  end;
end;

function TPriceList.Count: Integer;
begin
  FLock.Enter;
  try
    Result := FLines.Count;
  finally
    FLock.Leave;
  end;
end;

end.
```

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`, and call `LoadFromFile` without the encoding, which came with Delphi 2009.

## lock-on-shared-object

Monitor taken on Self of a class other units can see: any caller holding the instance can take the same lock

Anyone who holds the instance can lock it too. Code outside the class can then block or deadlock this method.

Default: OFF, warning.

**Wrong**

```pascal
type
  THits = class
  private
    FCount: Integer;
  public
    procedure Add;
  end;

procedure THits.Add;
begin
  TMonitor.Enter(Self);
  try
    Inc(FCount);
  finally
    TMonitor.Exit(Self);
  end;
end;
```

**Right**

```pascal
type
  THits = class
  private
    FCount: Integer;
    FLock: TObject;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add;
  end;

constructor THits.Create;
begin
  inherited Create;
  FLock := TObject.Create;
end;

destructor THits.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure THits.Add;
begin
  TMonitor.Enter(FLock);
  try
    Inc(FCount);
  finally
    TMonitor.Exit(FLock);
  end;
end;
```

## lock-on-unsuitable-object

A lock is taken on a string, a class reference, the global Application or Screen, or on an object that only this call of the routine can see. Needs --db

Each call creates its own list and locks that. No other thread ever waits, so the shared data is not protected at all.

Default: ON, warning.

**Wrong**

```pascal
type
  TGuard = class
  end;

procedure Count(var AHits: Integer);
var
  Lock: TGuard;
begin
  Lock := TGuard.Create;
  try
    TMonitor.Enter(Lock);
    try
      Inc(AHits);
    finally
      TMonitor.Exit(Lock);
    end;
  finally
    Lock.Free;
  end;
end;
```

**Right**

```pascal
type
  TGuard = class
  end;

  TCounter = class
  private
    FLock: TGuard;
    FHits: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Count;
  end;

constructor TCounter.Create;
begin
  inherited Create;
  FLock := TGuard.Create;
end;

destructor TCounter.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure TCounter.Count;
begin
  TMonitor.Enter(FLock);
  try
    Inc(FHits);
  finally
    TMonitor.Exit(FLock);
  end;
end;
```

**Delphi 5**

TMonitor came with Delphi 2009. In older versions use a TCriticalSection of the unit SyncObjs.

## lock-order-inversion

Two locks are taken in opposite order in two places (directly or through a call) -- two threads can deadlock

One thread holds the first lock and waits for the second, another the other way round. Both wait forever, rarely and only under load.

Default: ON, warning. The code uses `System.SyncObjs`.

**Wrong**

```pascal
type
  TBank = class
  private
    FAccounts, FJournal: TCriticalSection;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Book;
    procedure Report;
  end;

constructor TBank.Create;
begin
  inherited Create;
  FAccounts := TCriticalSection.Create;
  FJournal := TCriticalSection.Create;
end;

destructor TBank.Destroy;
begin
  FJournal.Free;
  FAccounts.Free;
  inherited;
end;

procedure TBank.Book;
begin
  FAccounts.Enter;
  try
    FJournal.Enter;
    try
      Writeln('book');
    finally
      FJournal.Leave;
    end;
  finally
    FAccounts.Leave;
  end;
end;

procedure TBank.Report;
begin
  FJournal.Enter;
  try
    FAccounts.Enter;
    try
      Writeln('report');
    finally
      FAccounts.Leave;
    end;
  finally
    FJournal.Leave;
  end;
end;
```

**Right**

```pascal
type
  TBank = class
  private
    FAccounts, FJournal: TCriticalSection;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Book;
    procedure Report;
  end;

constructor TBank.Create;
begin
  inherited Create;
  FAccounts := TCriticalSection.Create;
  FJournal := TCriticalSection.Create;
end;

destructor TBank.Destroy;
begin
  FJournal.Free;
  FAccounts.Free;
  inherited;
end;

procedure TBank.Book;
begin
  FAccounts.Enter;
  try
    FJournal.Enter;
    try
      Writeln('book');
    finally
      FJournal.Leave;
    end;
  finally
    FAccounts.Leave;
  end;
end;

procedure TBank.Report;
begin
  FAccounts.Enter;
  try
    FJournal.Enter;
    try
      Writeln('report');
    finally
      FJournal.Leave;
    end;
  finally
    FAccounts.Leave;
  end;
end;
```

## lock-record-copied

A lock that is a record (TRTLCriticalSection, TSpinLock, TLightweightMREW, Spring Lock / ReadWriteLock) is assigned to another variable or passed by value: the copy protects nothing. Needs --db

A lock record passed by value is a copy. The original stays free, and two threads run the protected code together.

Default: ON, warning. The code uses `System.SyncObjs`.

**Wrong**

```pascal
type
  THits = class
  private
    FLock: TLightweightMREW;
    FCount: Integer;
  public
    constructor Create;
    procedure Reset;
    procedure Count;
  end;

procedure AddOne(ALock: TLightweightMREW; var ACount: Integer);
begin
  ALock.BeginWrite;
  try
    Inc(ACount);
  finally
    ALock.EndWrite;
  end;
end;

constructor THits.Create;
begin
  inherited Create;
  FLock := Default(TLightweightMREW);
end;

procedure THits.Reset;
begin
  FCount := 0;
end;

procedure THits.Count;
begin
  AddOne(FLock, FCount);
end;
```

**Right**

```pascal
type
  THits = class
  private
    FLock: TLightweightMREW;
    FCount: Integer;
  public
    constructor Create;
    procedure Reset;
    procedure Count;
  end;

procedure AddOne(var ALock: TLightweightMREW; var ACount: Integer);
begin
  ALock.BeginWrite;
  try
    Inc(ACount);
  finally
    ALock.EndWrite;
  end;
end;

constructor THits.Create;
begin
  inherited Create;
  FLock := Default(TLightweightMREW);
end;

procedure THits.Reset;
begin
  FCount := 0;
end;

procedure THits.Count;
begin
  AddOne(FLock, FCount);
end;
```

## lock-release-kind-mismatch

A read lock is given back with the write release of the same read-write lock, or a write lock with the read release. Needs --db

A read lock given back as a write lock leaves the lock in a wrong state. Later writers hang or get in while readers are still active.

Default: ON, error. The code uses `System.SysUtils`.

**Wrong**

```pascal
type
  THits = class
  private
    FLock: TMultiReadExclusiveWriteSynchronizer;
    FCount: Integer;
  public
    procedure Reset;
    constructor Create;
    destructor Destroy; override;
    function Read: Integer;
  end;

constructor THits.Create;
begin
  inherited Create;
  FLock := TMultiReadExclusiveWriteSynchronizer.Create;
end;

destructor THits.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure THits.Reset;
begin
  FCount := 0;
end;

function THits.Read: Integer;
begin
  FLock.BeginRead;
  try
    Result := FCount;
  finally
    FLock.EndWrite;
  end;
end;
```

**Right**

```pascal
type
  THits = class
  private
    FLock: TMultiReadExclusiveWriteSynchronizer;
    FCount: Integer;
  public
    procedure Reset;
    constructor Create;
    destructor Destroy; override;
    function Read: Integer;
  end;

constructor THits.Create;
begin
  inherited Create;
  FLock := TMultiReadExclusiveWriteSynchronizer.Create;
end;

destructor THits.Destroy;
begin
  FLock.Free;
  inherited;
end;

procedure THits.Reset;
begin
  FCount := 0;
end;

function THits.Read: Integer;
begin
  FLock.BeginRead;
  try
    Result := FCount;
  finally
    FLock.EndRead;
  end;
end;
```

## lock-taken-twice

A TSpinLock or TLightweightMREW is taken again by the routine that holds it, directly or in a method of the same class it calls: the lock is not re-entrant and the thread waits for itself (CWE-764). Needs --db

The lock is not re-entrant. The second request waits until the first is released, by the very thread that is waiting.

Default: ON, error. The code uses `System.SyncObjs`.

**Wrong**

```pascal
type
  TTally = class
  private
    FLock: TLightweightMREW;
    FCount: Integer;
  public
    constructor Create;
    procedure Reset;
    procedure Add;
    procedure AddTwo;
  end;

constructor TTally.Create;
begin
  inherited Create;
  FLock := Default(TLightweightMREW);
end;

procedure TTally.Reset;
begin
  FCount := 0;
end;

procedure TTally.Add;
begin
  FLock.BeginWrite;
  try
    Inc(FCount);
  finally
    FLock.EndWrite;
  end;
end;

procedure TTally.AddTwo;
begin
  FLock.BeginWrite;
  try
    Add;
    Add;
  finally
    FLock.EndWrite;
  end;
end;
```

**Right**

```pascal
type
  TTally = class
  private
    FLock: TLightweightMREW;
    FCount: Integer;
  public
    constructor Create;
    procedure Reset;
    procedure Add;
    procedure AddTwo;
  end;

constructor TTally.Create;
begin
  inherited Create;
  FLock := Default(TLightweightMREW);
end;

procedure TTally.Reset;
begin
  FCount := 0;
end;

procedure TTally.Add;
begin
  FLock.BeginWrite;
  try
    Inc(FCount);
  finally
    FLock.EndWrite;
  end;
end;

procedure TTally.AddTwo;
begin
  FLock.BeginWrite;
  try
    Inc(FCount, 2);
  finally
    FLock.EndWrite;
  end;
end;
```

## loop-condition-invariant

Loop condition never changes inside the body -- the loop cannot end or never runs again

The body never changes what the condition reads. The loop either does not start or does not end.

Default: ON, warning.

**Wrong**

```pascal
procedure PrintCountdown(AStart: Integer);
var
  I, Printed: Integer;
begin
  I := AStart;
  Printed := 0;
  while I > 0 do
    Inc(Printed);
  Writeln(Printed);
end;
```

**Right**

```pascal
procedure PrintCountdown(AStart: Integer);
var
  I, Printed: Integer;
begin
  I := AStart;
  Printed := 0;
  while I > 0 do
  begin
    Inc(Printed);
    Dec(I);
  end;
  Writeln(Printed);
end;
```

## loop-executes-at-most-once

Loop body starts with Exit/Break/raise -- runs at most once

The body leaves the loop in its first statement, so only the first item is ever handled.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure ShowNames(AList: TStrings);
var
  I: Integer;
begin
  for I := 0 to AList.Count - 1 do
  begin
    Break;
    Writeln(I, AList[I]);
  end;
end;
```

**Right**

```pascal
procedure ShowNames(AList: TStrings);
var
  I: Integer;
begin
  for I := 0 to AList.Count - 1 do
    Writeln(I, AList[I]);
end;
```

## loop-index-exceeds-static-array

A for loop whose constant bound runs past the declared bounds of a static array it indexes with the bare counter (X\[I])

The array ends before the loop does. Without range checking the loop writes into the memory of other variables.

Default: ON, warning.

**Wrong**

```pascal
procedure Clear;
var
  Slots: array[0..9] of Integer;
  I: Integer;
begin
  for I := 0 to 10 do
    Slots[I] := 0;
  Writeln(Slots[0]);
end;
```

**Right**

```pascal
procedure Clear;
var
  Slots: array[0..9] of Integer;
  I: Integer;
begin
  for I := Low(Slots) to High(Slots) do
    Slots[I] := 0;
  Writeln(Slots[0]);
end;
```

## loop-off-by-one

For-loop bound runs one past the last valid index (High/Length/Count used as an upper index, or counting down from the count).

The last valid index is Count - 1. The first pass deletes past the end of the list and raises.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure RemoveAll(AList: TStrings);
var
  I: Integer;
begin
  for I := AList.Count downto 0 do
    AList.Delete(I);
end;
```

**Right**

```pascal
procedure RemoveAll(AList: TStrings);
var
  I: Integer;
begin
  for I := AList.Count - 1 downto 0 do
    AList.Delete(I);
end;
```

## loop-var-too-narrow

For-loop counter is a small ordinal (Byte / Word / SmallInt ...) but the bound is a runtime count: the counter overflows once the collection is larger than its range (CWE-197). Declare it Integer.

A Byte counts to 255. With a longer list the counter wraps or raises a range error.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
procedure PrintAll(AList: TStrings);
var
  I: Byte;
begin
  for I := 0 to AList.Count - 1 do
    Writeln(I, ': ', AList[I]);
end;
```

**Right**

```pascal
procedure PrintAll(AList: TStrings);
var
  I: Integer;
begin
  for I := 0 to AList.Count - 1 do
    Writeln(I, ': ', AList[I]);
end;
```

## lossy-cast

Ansi-narrowing cast of a Unicode string -- characters outside the code page are lost (W1057)

AnsiString can hold only the characters of one code page. All others turn into question marks, without any error.

Default: OFF, info.

**Wrong**

```pascal
function ToBytes(const AName: string): AnsiString;
begin
  Result := AnsiString(AName);
end;
```

**Right**

```pascal
function ToBytes(const AName: string): UTF8String;
begin
  Result := UTF8String(AName);
end;
```

## main-thread-deadlock

The main thread waits for a lock or a thread, and the worker that keeps it calls Synchronize or SendMessage first -- both wait for ever

The thread keeps the lock while Synchronize waits for the main thread. When the user clicks the button at that moment, the main thread waits for the lock. Neither goes on, and the window freezes.

Default: OFF, warning.

**Wrong**

```pascal
unit ImportForms;

interface

uses
  System.Classes, System.SyncObjs, Vcl.Forms, Vcl.StdCtrls;

type
  TImportThread = class(TThread)
  private
    FGate: TCriticalSection;
    FRowCount: Integer;
    FError: string;
    procedure ShowProgress;
  protected
    procedure Execute; override;
  public
    constructor Create;
    destructor Destroy; override;
    function RowCount: Integer;
    property Error: string read FError;
  end;

  TImportForm = class(TForm)
    CountButton: TButton;
    procedure CountButtonClick(Sender: TObject);
  private
    FImport: TImportThread;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

implementation

uses
  System.SysUtils;

{$R *.dfm}

constructor TImportThread.Create;
begin
  inherited Create(False);
  FGate := TCriticalSection.Create;
end;

destructor TImportThread.Destroy;
begin
  inherited Destroy;
  FGate.Free;
end;

procedure TImportThread.ShowProgress;
begin
  Application.Title := 'Importing';
end;

procedure TImportThread.Execute;
begin
  try
    FGate.Enter;
    try
      Inc(FRowCount);
      Synchronize(ShowProgress);
    finally
      FGate.Leave;
    end;
  except
    on E: Exception do
      FError := E.Message;
  end;
end;

function TImportThread.RowCount: Integer;
begin
  FGate.Enter;
  try
    Result := FRowCount;
  finally
    FGate.Leave;
  end;
end;

constructor TImportForm.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FImport := TImportThread.Create;
end;

destructor TImportForm.Destroy;
begin
  FImport.Free;
  inherited Destroy;
end;

procedure TImportForm.CountButtonClick(Sender: TObject);
begin
  CountButton.Caption := IntToStr(FImport.RowCount);
end;

end.
```

```dfm
object ImportForm: TImportForm
  Caption = 'Import'
  ClientHeight = 80
  ClientWidth = 200
  object CountButton: TButton
    Left = 16
    Top = 16
    Width = 160
    Height = 25
    Caption = 'Rows so far'
    TabOrder = 0
    OnClick = CountButtonClick
  end
end
```

**Right**

```pascal
unit ImportForms;

interface

uses
  System.Classes, System.SyncObjs, Vcl.Forms, Vcl.StdCtrls;

type
  TImportThread = class(TThread)
  private
    FGate: TCriticalSection;
    FRowCount: Integer;
    FError: string;
    procedure ShowProgress;
  protected
    procedure Execute; override;
  public
    constructor Create;
    destructor Destroy; override;
    function RowCount: Integer;
    property Error: string read FError;
  end;

  TImportForm = class(TForm)
    CountButton: TButton;
    procedure CountButtonClick(Sender: TObject);
  private
    FImport: TImportThread;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

implementation

uses
  System.SysUtils;

{$R *.dfm}

constructor TImportThread.Create;
begin
  inherited Create(False);
  FGate := TCriticalSection.Create;
end;

destructor TImportThread.Destroy;
begin
  inherited Destroy;
  FGate.Free;
end;

procedure TImportThread.ShowProgress;
begin
  Application.Title := 'Importing';
end;

procedure TImportThread.Execute;
begin
  try
    FGate.Enter;
    try
      Inc(FRowCount);
    finally
      FGate.Leave;
    end;
    Synchronize(ShowProgress);
  except
    on E: Exception do
      FError := E.Message;
  end;
end;

function TImportThread.RowCount: Integer;
begin
  FGate.Enter;
  try
    Result := FRowCount;
  finally
    FGate.Leave;
  end;
end;

constructor TImportForm.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FImport := TImportThread.Create;
end;

destructor TImportForm.Destroy;
begin
  FImport.Free;
  inherited Destroy;
end;

procedure TImportForm.CountButtonClick(Sender: TObject);
begin
  CountButton.Caption := IntToStr(FImport.RowCount);
end;

end.
```

```dfm
object ImportForm: TImportForm
  Caption = 'Import'
  ClientHeight = 80
  ClientWidth = 200
  object CountButton: TButton
    Left = 16
    Top = 16
    Width = 160
    Height = 25
    Caption = 'Rows so far'
    TabOrder = 0
    OnClick = CountButtonClick
  end
end
```

## managed-type-raw-memory

FillChar, Move or GetMem on a managed type

FillChar overwrites the string pointer without releasing the string. The memory leaks, and copying such a record with Move later ends in an access violation.

Default: OFF, warning.

**Wrong**

```pascal
type
  TPerson = record
    Name: string;
    Age: Integer;
  end;

procedure Reset(var APerson: TPerson);
begin
  FillChar(APerson, SizeOf(APerson), 0);
end;
```

**Right**

```pascal
type
  TPerson = record
    Name: string;
    Age: Integer;
  end;

procedure Reset(var APerson: TPerson);
begin
  APerson := Default(TPerson);
end;
```

**Delphi 5**

Default came with Delphi 2009. In Delphi 5 call Finalize(APerson) before FillChar.

## manual-rounding

Trunc(X + 0.5) misrounds negative values and is not Round (which rounds half to even): use Round, or SimpleRoundTo / RoundTo when half-up is intended.

Trunc cuts towards zero. Adding 0.5 first rounds negative values the wrong way.

Default: OFF, info.

**Wrong**

```pascal
function Hundredths(const ALength: Double): Int64;
begin
  Result := Trunc(ALength * 100 + 0.5);
end;
```

**Right**

```pascal
function Hundredths(const ALength: Double): Int64;
begin
  Result := Round(ALength * 100);
end;
```

## math-argument-out-of-domain

Sqrt, Ln, Log10, ArcSin and similar with a constant argument the function is not defined for, also through a local that always holds it

The function is not defined for this value, so the call raises an invalid operation at run time.

Default: ON, warning.

**Wrong**

```pascal
function Scale: Double;
begin
  Result := Ln(0);
end;
```

**Right**

```pascal
function Scale: Double;
begin
  Result := Ln(1);
end;
```

## math-single-overload

Power on all-Single variable arguments binds the Single overload; the result feeds a Double / Extended variable

With Single arguments Power computes in Single. The Double result has only about seven correct digits.

Default: OFF, warning. The code uses `System.Math`.

**Wrong**

```pascal
procedure Growth(ARate, AYears: Single; out AResult: Double);
var
  Rate: Single;
  Years: Single;
begin
  Rate := ARate;
  Years := AYears;
  AResult := Power(Rate, Years);
end;
```

**Right**

```pascal
procedure Growth(ARate, AYears: Single; out AResult: Double);
var
  Rate: Single;
  Years: Single;
begin
  Rate := ARate;
  Years := AYears;
  AResult := Power(Double(Rate), Double(Years));
end;
```

## member-hides-ancestor-member

Field, variable, constant, method or property hides a member of the same name of an ancestor or of the class a helper extends

The class now has two fields of the same name. Base class code writes one of them and new code reads the other.

Default: OFF, warning.

**Wrong**

```pascal
type
  TShape = class
  protected
    FName: string;
  end;
  TSquare = class(TShape)
  private
    FName: string;
  public
    procedure Rename(const AName: string);
    function Title: string;
  end;

procedure TSquare.Rename(const AName: string);
begin
  FName := AName;
end;

function TSquare.Title: string;
begin
  Result := FName;
end;
```

**Right**

```pascal
type
  TShape = class
  protected
    FName: string;
  end;
  TSquare = class(TShape)
  public
    procedure Rename(const AName: string);
    function Title: string;
  end;

procedure TSquare.Rename(const AName: string);
begin
  FName := AName;
end;

function TSquare.Title: string;
begin
  Result := FName;
end;
```

## memory-op-count-exceeds-buffer

Move / CopyMemory / MoveMemory / FillChar with a byte count (a literal or SizeOf of a larger variable) larger than the destination buffer. Only variables of known size are judged: scalars and arrays with literal bounds

The count is larger than the target. The bytes past the end overwrite other variables or the return address.

Default: ON, warning.

**Wrong**

```pascal
procedure ClearHeader;
var
  Header: array[0..15] of Byte;
begin
  FillChar(Header, 32, 0);
  Writeln(Header[0]);
end;
```

**Right**

```pascal
procedure ClearHeader;
var
  Header: array[0..15] of Byte;
begin
  FillChar(Header, SizeOf(Header), 0);
  Writeln(Header[0]);
end;
```

## message-handler-without-inherited

Message handler without inherited or default handler

The handler replaces the work of the base class. The control then no longer does what it did with the message before.

Default: OFF, warning. The code uses `Winapi.Messages, Vcl.Controls`.

**Wrong**

```pascal
type
  TBadge = class(TCustomControl)
  protected
    procedure WMSize(var AMessage: TWMSize); message WM_SIZE;
  end;

procedure TBadge.WMSize(var AMessage: TWMSize);
begin
  Invalidate;
end;
```

**Right**

```pascal
type
  TBadge = class(TCustomControl)
  protected
    procedure WMSize(var AMessage: TWMSize); message WM_SIZE;
  end;

procedure TBadge.WMSize(var AMessage: TWMSize);
begin
  inherited;
  Invalidate;
end;
```

## min-max-constant-result

Nested Min / Max with swapped bounds: the result is always the outer bound

The bounds are swapped, so the result is always the same bound and the value is ignored.

Default: ON, warning. The code uses `System.Math`.

**Wrong**

```pascal
function ClampPercent(AValue: Integer): Integer;
begin
  Result := Min(Max(AValue, 100), 0);
end;
```

**Right**

```pascal
function ClampPercent(AValue: Integer): Integer;
begin
  Result := Max(Min(AValue, 100), 0);
end;
```

## misleading-indentation

Statement is indented as if it were controlled by the preceding if/while/for but is not -- likely a missing begin/end

Only the first statement belongs to the if. The second runs every time, although the layout says otherwise.

Default: ON, warning.

**Wrong**

```pascal
procedure Close(AOpen: Boolean; var ACount: Integer);
begin
  if AOpen then
    Writeln('closing');
    Dec(ACount);
end;
```

**Right**

```pascal
procedure Close(AOpen: Boolean; var ACount: Integer);
begin
  if AOpen then
  begin
    Writeln('closing');
    Dec(ACount);
  end;
end;
```

## missing-inherited-call

Component hook override without inherited

The hook of the base class does its own work, for example fixing up references after loading. Without inherited it is lost.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TPanelModel = class(TComponent)
  protected
    procedure Loaded; override;
  end;

procedure TPanelModel.Loaded;
begin
  Tag := 1;
end;
```

**Right**

```pascal
type
  TPanelModel = class(TComponent)
  protected
    procedure Loaded; override;
  end;

procedure TPanelModel.Loaded;
begin
  inherited;
  Tag := 1;
end;
```

## missing-inherited-ctor

Constructor without an inherited call

Without inherited the base class is never set up. Its fields stay nil, and the first method that uses them fails.

Default: OFF, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TNameList = class(TStringList)
  public
    constructor Create;
  end;

constructor TNameList.Create;
begin
  Sorted := True;
end;
```

**Right**

```pascal
type
  TNameList = class(TStringList)
  public
    constructor Create;
  end;

constructor TNameList.Create;
begin
  inherited Create;
  Sorted := True;
end;
```

## missing-inherited-dtor

Destructor without an inherited call

The base class never releases its own memory. Each destroyed object leaks it.

Default: ON, warning. The code uses `System.Classes`.

**Wrong**

```pascal
type
  TNameList = class(TStringList)
  private
    FIndex: TStringList;
  public
    destructor Destroy; override;
  end;

destructor TNameList.Destroy;
begin
  FIndex.Free;
end;
```

**Right**

```pascal
type
  TNameList = class(TStringList)
  private
    FIndex: TStringList;
  public
    destructor Destroy; override;
  end;

destructor TNameList.Destroy;
begin
  FIndex.Free;
  inherited;
end;
```

## mixed-and-or-without-brackets

and and or in one condition without brackets around the and: A or B and C means A or (B and C)

In Pascal, and binds tighter than or. The first version lets everybody in who is an administrator, also with a locked account, and nobody sees it in the review.

Default: OFF, hint.

**Wrong**

```pascal
function MayOpen(AIsOwner, AIsAdmin, AIsLocked: Boolean): Boolean;
begin
  Result := AIsAdmin or AIsOwner and not AIsLocked;
end;
```

**Right**

```pascal
function MayOpen(AIsOwner, AIsAdmin, AIsLocked: Boolean): Boolean;
begin
  Result := (AIsAdmin or AIsOwner) and not AIsLocked;
end;
```

## modal-form-not-freed

A dialog is created with an owner, shown and not freed: every call leaves one more in memory; lint-all only

The owner frees the dialog, but only when the program ends. After a day of work there are 200 hidden dialogs in memory, each with its window handles.  Off by default: 1 finding in 25 sets of real source is too few to judge the rule.

Default: OFF, hint.

**Wrong**

```pascal
unit Ask.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TAskForm = class(TForm)
    NameEdit: TEdit;
    OkButton: TButton;
    CancelButton: TButton;
  end;

function AskName(const AOld: string): string;

implementation

{$R *.dfm}

uses
  Vcl.Controls;

function AskName(const AOld: string): string;
var
  LForm: TAskForm;
begin
  Result := AOld;
  LForm := TAskForm.Create(Application);
  if LForm.ShowModal = mrOk then
    Result := LForm.NameEdit.Text;
end;

end.
```

```dfm
object AskForm: TAskForm
  BorderStyle = bsDialog
  Caption = 'Name'
  Position = poScreenCenter
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    TabOrder = 0
  end
  object OkButton: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
  object CancelButton: TButton
    Left = 88
    Top = 40
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
end
```

**Right**

```pascal
unit Ask.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TAskForm = class(TForm)
    NameEdit: TEdit;
    OkButton: TButton;
    CancelButton: TButton;
  end;

function AskName(const AOld: string): string;

implementation

{$R *.dfm}

uses
  Vcl.Controls;

function AskName(const AOld: string): string;
var
  LForm: TAskForm;
begin
  Result := AOld;
  LForm := TAskForm.Create(nil);
  try
    if LForm.ShowModal = mrOk then
      Result := LForm.NameEdit.Text;
  finally
    LForm.Free;
  end;
end;

end.
```

```dfm
object AskForm: TAskForm
  BorderStyle = bsDialog
  Caption = 'Name'
  Position = poScreenCenter
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    TabOrder = 0
  end
  object OkButton: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
  object CancelButton: TButton
    Left = 88
    Top = 40
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
end
```

## modal-result-ignored

A dialog has OK and Cancel, and no code looks which one was pressed; lint-all only

The user presses Cancel, and the name is taken all the same.  Off by default: 1 finding in 25 sets of real source is too few to judge the rule.

Default: OFF, warning.

**Wrong**

```pascal
unit Ask.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TAskForm = class(TForm)
    NameEdit: TEdit;
    OkButton: TButton;
    CancelButton: TButton;
  end;

function AskName(const AOld: string): string;

implementation

{$R *.dfm}

function AskName(const AOld: string): string;
var
  LForm: TAskForm;
begin
  Result := AOld;
  LForm := TAskForm.Create(nil);
  try
    LForm.ShowModal;
    Result := LForm.NameEdit.Text;
  finally
    LForm.Free;
  end;
end;

end.
```

```dfm
object AskForm: TAskForm
  BorderStyle = bsDialog
  Caption = 'Name'
  Position = poScreenCenter
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    TabOrder = 0
  end
  object OkButton: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
  object CancelButton: TButton
    Left = 88
    Top = 40
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
end
```

**Right**

```pascal
unit Ask.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TAskForm = class(TForm)
    NameEdit: TEdit;
    OkButton: TButton;
    CancelButton: TButton;
  end;

function AskName(const AOld: string): string;

implementation

{$R *.dfm}

uses
  Vcl.Controls;

function AskName(const AOld: string): string;
var
  LForm: TAskForm;
begin
  Result := AOld;
  LForm := TAskForm.Create(nil);
  try
    if LForm.ShowModal = mrOk then
      Result := LForm.NameEdit.Text;
  finally
    LForm.Free;
  end;
end;

end.
```

```dfm
object AskForm: TAskForm
  BorderStyle = bsDialog
  Caption = 'Name'
  Position = poScreenCenter
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 121
    Height = 21
    TabOrder = 0
  end
  object OkButton: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
  object CancelButton: TButton
    Left = 88
    Top = 40
    Width = 75
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
end
```

## modal-window-in-synchronize

Code given to TThread.Synchronize or TThread.Queue opens a window that waits for the user, directly or through calls: other waiting calls and their threads stand still; lint-all only

The thread waits until the user answers, and so does every other thread whose call stands behind this one in the queue. If the user is at lunch, the import stands still for an hour. Keep the text, and show it when the work is done.

Default: ON, warning.

**Wrong**

```pascal
unit PriceImport;

interface

uses
  System.SysUtils, System.Classes;

type
  TPriceImport = class(TThread)
  private
    FMessage: string;
    procedure ShowError;
  protected
    procedure Execute; override;
  end;

implementation

uses
  Vcl.Dialogs;

procedure TPriceImport.ShowError;
begin
  ShowMessage(FMessage);
end;

procedure TPriceImport.Execute;
begin
  try
    FMessage := 'Line 3 has no number';
    Synchronize(ShowError);
  except
    on E: Exception do
      FMessage := E.Message;
  end;
end;

end.
```

**Right**

```pascal
unit PriceImport;

interface

uses
  System.SysUtils, System.Classes;

type
  TPriceImport = class(TThread)
  private
    FMessage: string;
    FErrors: TStrings;
    procedure AddError;
  protected
    procedure Execute; override;
  public
    property Errors: TStrings read FErrors write FErrors;
  end;

implementation

procedure TPriceImport.AddError;
begin
  FErrors.Add(FMessage);
end;

procedure TPriceImport.Execute;
begin
  try
    FMessage := 'Line 3 has no number';
    Synchronize(AddError);
  except
    on E: Exception do
      FMessage := E.Message;
  end;
end;

end.
```

## money-as-float

Money amount held as floating point

Floating-point types cannot hold 0.1 exactly. Sums of amounts drift by a cent, and totals no longer match.

Default: ON, warning.

**Wrong**

```pascal
type
  TOrderLine = record
    Price: Double;
    Quantity: Integer;
  end;

function Total(const ALine: TOrderLine): Double;
begin
  Result := ALine.Price * ALine.Quantity;
end;
```

**Right**

```pascal
type
  TOrderLine = record
    Price: Currency;
    Quantity: Integer;
  end;

function Total(const ALine: TOrderLine): Currency;
begin
  Result := ALine.Price * ALine.Quantity;
end;
```

## move-one-element-too-many

Move closes the gap of a deleted entry with Count - I instead of Count - I - 1 entries: the last one is read from beyond the end

Behind the entry that goes away stand `Count - Index - 1` entries. Moving `Count - Index` of them reads one entry behind the last one. Mostly that is only garbage in a place that nobody looks at. When the array is full, the read goes past its memory, and that is an access violation once in a while.

Default: ON, warning.

**Wrong**

```pascal
type
  TPriceList = class
  private
    FPrices: array of Currency;
    FCount: Integer;
  public
    procedure Delete(AIndex: Integer);
  end;

procedure TPriceList.Delete(AIndex: Integer);
begin
  Move(FPrices[AIndex + 1], FPrices[AIndex], (FCount - AIndex) * SizeOf(Currency));
  Dec(FCount);
end;
```

**Right**

```pascal
type
  TPriceList = class
  private
    FPrices: array of Currency;
    FCount: Integer;
  public
    procedure Delete(AIndex: Integer);
  end;

procedure TPriceList.Delete(AIndex: Integer);
begin
  if AIndex < FCount - 1 then
    Move(FPrices[AIndex + 1], FPrices[AIndex], (FCount - AIndex - 1) * SizeOf(Currency));
  Dec(FCount);
end;
```

## multiple-loop-jumps

A loop with more than one Break or Continue (Sonar S135)

Several jumps make it hard to see when a pass ends and when the loop does.

Default: OFF, hint.

**Wrong**

```pascal
procedure Show(const AValues: array of Integer);
var
  Value: Integer;
begin
  for Value in AValues do
  begin
    Write(Value);
    if Value = 0 then
      Continue;
    if Value < 0 then
      Break;
    Writeln;
  end;
end;
```

**Right**

```pascal
procedure Show(const AValues: array of Integer);
var
  Value: Integer;
begin
  for Value in AValues do
  begin
    Write(Value);
    if Value < 0 then
      Break;
    if Value <> 0 then
      Writeln;
  end;
end;
```

**Delphi 5**

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.

## mutable-dictionary-key

Dictionary key whose GetHashCode reads a field that can change after the key was added

The hash is computed when the key is added. After a change of the field the entry can no longer be found.

Default: OFF, warning. The code uses `System.Generics.Collections`.

**Wrong**

```pascal
type
  TKey = class
  private
    FCode: Integer;
  public
    constructor Create(ACode: Integer);
    function Equals(AObject: TObject): Boolean; override;
    function GetHashCode: Integer; override;
    property Code: Integer read FCode write FCode;
  end;

constructor TKey.Create(ACode: Integer);
begin
  inherited Create;
  FCode := ACode;
end;

function TKey.Equals(AObject: TObject): Boolean;
begin
  Result := (AObject is TKey) and (TKey(AObject).FCode = FCode);
end;

function TKey.GetHashCode: Integer;
begin
  Result := FCode;
end;

function NewMap: TDictionary<TKey, string>;
begin
  Result := TDictionary<TKey, string>.Create;
end;
```

**Right**

```pascal
type
  TKey = class
  private
    FCode: Integer;
  public
    constructor Create(ACode: Integer);
    function Equals(AObject: TObject): Boolean; override;
    function GetHashCode: Integer; override;
    property Code: Integer read FCode;
  end;

constructor TKey.Create(ACode: Integer);
begin
  inherited Create;
  FCode := ACode;
end;

function TKey.Equals(AObject: TObject): Boolean;
begin
  Result := (AObject is TKey) and (TKey(AObject).FCode = FCode);
end;

function TKey.GetHashCode: Integer;
begin
  Result := FCode;
end;

function NewMap: TDictionary<TKey, string>;
begin
  Result := TDictionary<TKey, string>.Create;
end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
