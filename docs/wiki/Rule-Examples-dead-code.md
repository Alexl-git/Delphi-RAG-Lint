# Rule examples: dead code

All groups: [Rule examples](Rule-Examples).

## boolean-comparison-true

Redundant comparison with boolean literal (use the expression directly)

A Boolean is already a condition. The comparison adds nothing, and with a value from a C library, where True may be 1 or -1, it is even wrong.

Default: ON, info. The code uses `Vcl.Controls`.

**Wrong**

```pascal
procedure HideIfShown(AControl: TControl);
begin
  if AControl.Visible = True then
    AControl.Hide;
end;
```

**Right**

```pascal
procedure HideIfShown(AControl: TControl);
begin
  if AControl.Visible then
    AControl.Hide;
end;
```

## boolean-result-returned-directly

Redundant if/else assigning True/False to Result. Write 'Result := \<cond>' (or 'Result := not \<cond>') directly.

The comparison already gives True or False. The if only translates it into itself.

Default: ON, info.

**Wrong**

```pascal
function IsEmptyOrder(ALineCount: Integer): Boolean;
begin
  if ALineCount = 0 then
    Result := True
  else
    Result := False;
end;
```

**Right**

```pascal
function IsEmptyOrder(ALineCount: Integer): Boolean;
begin
  Result := ALineCount = 0;
end;
```

## case-same-branches

Case branches have identical bodies -- merge the labels or the branches are a copy-paste error

Two branches do the same. Either they belong together, or somebody copied one and forgot to change it. Labels in one line say that it is meant. A `case` that is a table, with one short statement per label, is not reported.

Default: ON, info.

**Wrong**

```pascal
type
  TSeason = (seSpring, seSummer, seAutumn, seWinter);

function HeatingHours(ASeason: TSeason): Integer;
begin
  case ASeason of
    seSpring:
      begin
        Result := 6;
        Writeln('heating at night');
      end;
    seSummer: Result := 0;
    seAutumn:
      begin
        Result := 6;
        Writeln('heating at night');
      end;
  else
    Result := 14;
  end;
end;
```

**Right**

```pascal
type
  TSeason = (seSpring, seSummer, seAutumn, seWinter);

function HeatingHours(ASeason: TSeason): Integer;
begin
  case ASeason of
    seSpring, seAutumn:
      begin
        Result := 6;
        Writeln('heating at night');
      end;
    seSummer: Result := 0;
  else
    Result := 14;
  end;
end;
```

## command-does-nothing

Button or menu item without a click event, Action, ModalResult or use in code: the user clicks and nothing happens

The user clicks Find and nothing happens. He clicks again and then calls for help.

Default: ON, warning. The code uses `Vcl.Forms, Vcl.StdCtrls`.

**Wrong**

```pascal
type
  TSearchForm = class(TForm)
    FindButton: TButton;
    CloseButton: TButton;
  end;

{$R *.dfm}
```

```dfm
object SearchForm: TSearchForm
  object CloseButton: TButton
    Caption = 'Close'
    ModalResult = 2
  end
  object FindButton: TButton
    Caption = 'Find'
  end
end
```

**Right**

```pascal
type
  TSearchForm = class(TForm)
    FindButton: TButton;
    CloseButton: TButton;
    procedure FindButtonClick(Sender: TObject);
  end;

{$R *.dfm}

procedure TSearchForm.FindButtonClick(Sender: TObject);
begin
  Caption := 'searching';
end;
```

```dfm
object SearchForm: TSearchForm
  object CloseButton: TButton
    Caption = 'Close'
    ModalResult = 2
  end
  object FindButton: TButton
    Caption = 'Find'
    OnClick = FindButtonClick
  end
end
```

## commented-out-code

Comment appears to be commented-out code (assignment, call, if or for); an example indented under the prose of its comment block and a comment in a DB-RAD generated routine are not reported

Nobody knows whether the line is still needed, wrong or a reminder, so nobody dares to delete it. The version control keeps the old text.

Default: OFF, hint. The code uses `System.Classes`.

**Wrong**

```pascal
procedure ResetList(ANames: TStrings);
begin
  ANames.Clear;
  // ANames.Add('default');
end;
```

**Right**

```pascal
procedure ResetList(ANames: TStrings);
begin
  ANames.Clear;
end;
```

## dfm-component-unused

Non-visual form-file component that no form-file property links, that binds no event, that no code names and that no string looks up (FindComponent); lint-all only

Nobody knows whether the timer is needed. Nothing uses it, but nobody dares to delete it, and it is created with every start.

Default: ON, hint.

**Wrong**

```dfm
object MainForm: TMainForm
  object SaveAction: TAction
    Caption = 'Save'
  end
  object SaveButton: TButton
    Action = SaveAction
  end
  object OldTimer: TTimer
    Interval = 500
  end
end
```

**Right**

```dfm
object MainForm: TMainForm
  object SaveAction: TAction
    Caption = 'Save'
  end
  object SaveButton: TButton
    Action = SaveAction
  end
end
```

## function-result-ignored

Result of a same-unit function call is discarded

The function only computes a value. Calling it without using the value does nothing, and the reader expects an effect.

Default: OFF, hint.

**Wrong**

```pascal
function NextNumber(ANumber: Integer): Integer;
begin
  Result := ANumber + 1;
end;

procedure Advance(var ANumber: Integer);
begin
  NextNumber(ANumber);
end;
```

**Right**

```pascal
function NextNumber(ANumber: Integer): Integer;
begin
  Result := ANumber + 1;
end;

procedure Advance(var ANumber: Integer);
begin
  ANumber := NextNumber(ANumber);
end;
```

## function-result-never-used

No call of a function uses its result: a failure goes unseen, or the function is a procedure; lint-all only

CopyOrders returns False when the copy failed, but no call in the program looks at that. The day is closed without a backup and nobody hears of it. The finding stands once at the function and names the calls.

Default: OFF, hint.

**Wrong**

```pascal
unit Backup;

interface

procedure CloseDay(const AFolder: string);

implementation

uses
  System.SysUtils;

function CopyOrders(const AFolder: string): Boolean;
begin
  Result := RenameFile('Orders.new', AFolder + '\Orders.bak');
end;

procedure CloseDay(const AFolder: string);
begin
  CopyOrders(AFolder);
end;

end.
```

**Right**

```pascal
unit Backup;

interface

procedure CloseDay(const AFolder: string);

implementation

uses
  System.SysUtils;

type
  EBackupFailed = class(Exception);

function CopyOrders(const AFolder: string): Boolean;
begin
  Result := RenameFile('Orders.new', AFolder + '\Orders.bak');
end;

procedure CloseDay(const AFolder: string);
begin
  if not CopyOrders(AFolder) then
    raise EBackupFailed.Create('The orders were not copied');
end;

end.
```

## hanging-handler

Event-handler-shaped method bound in no form file and assigned or called nowhere in code

The method looks like an event handler, but no event calls it. A button that lost its handler does nothing, and the code suggests that it works.

Default: ON, warning.

**Wrong**

```pascal
unit Ex_hanging_handler;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearchForm = class(TForm)
    btnClear: TButton;
    procedure btnClearClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TSearchForm.btnClearClick(Sender: TObject);
begin
  Caption := 'Search';
end;

end.
```

```dfm
object SearchForm: TSearchForm
  object btnClear: TButton
  end
end
```

**Right**

```pascal
unit Ex_hanging_handler;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TSearchForm = class(TForm)
    btnClear: TButton;
    procedure btnClearClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TSearchForm.btnClearClick(Sender: TObject);
begin
  Caption := 'Search';
end;

end.
```

```dfm
object SearchForm: TSearchForm
  object btnClear: TButton
    OnClick = btnClearClick
  end
end
```

## identical-then-else

then and else branches are identical

Both branches do the same, so the condition has no effect. Usually one branch was copied and not adapted.

Default: ON, warning.

**Wrong**

```pascal
procedure AddShipping(AExpress: Boolean; var ATotal: Integer);
begin
  if AExpress then
    Inc(ATotal, 5)
  else
    Inc(ATotal, 5);
end;
```

**Right**

```pascal
procedure AddShipping(AExpress: Boolean; var ATotal: Integer);
begin
  if AExpress then
    Inc(ATotal, 10)
  else
    Inc(ATotal, 5);
end;
```

## identity-op

Identity operation (x+0, x-0, x\*1, x div 1, x shl 0 ...) has no effect or is a constant -- drop it or write the intended value.

Adding 0 or multiplying by 1 changes nothing. Often another value or constant was meant.

Default: ON, info.

**Wrong**

```pascal
function Total(ANet, ATax: Integer): Integer;
begin
  Result := ANet + ATax * 1;
end;
```

**Right**

```pascal
function Total(ANet, ATax: Integer): Integer;
begin
  Result := ANet + ATax;
end;
```

## needless-exit

Exit as the last statement of a routine does nothing -- remove it

The routine ends there anyway. `Exit(Result)` as the last statement gives the function the value it has already. A plain `Exit` there is reported by `redundant-continue-exit`.

Default: ON, hint.

**Wrong**

```pascal
function Twice(AValue: Integer): Integer;
begin
  Result := AValue * 2;
  Exit(Result);
end;
```

**Right**

```pascal
function Twice(AValue: Integer): Integer;
begin
  Result := AValue * 2;
end;
```

## nonminimal-bool

Negated comparison can be written without not: use \<> for not (A = B), = for not (A \<> B), A not in S for not (A in S).

A negated comparison has to be turned around in the head. The direct operator says it at once.

Default: OFF, info.

**Wrong**

```pascal
function IsOther(AId, ACurrent: Integer): Boolean;
begin
  Result := not (AId = ACurrent);
end;
```

**Right**

```pascal
function IsOther(AId, ACurrent: Integer): Boolean;
begin
  Result := AId <> ACurrent;
end;
```

## override-only-inherited

Override that only calls inherited

The override changes nothing. It has to be read, kept in step with the base class and stepped through while debugging.

Default: OFF, hint.

**Wrong**

```pascal
type
  TBase = class
  public
    procedure Save; virtual;
  end;
  TOrder = class(TBase)
  public
    procedure Save; override;
  end;

procedure TBase.Save;
begin
  Writeln('saved');
end;

procedure TOrder.Save;
begin
  inherited;
end;
```

**Right**

```pascal
type
  TBase = class
  public
    procedure Save; virtual;
  end;
  TOrder = class(TBase)
  end;

procedure TBase.Save;
begin
  Writeln('saved');
end;
```

## own-routine-without-caller

A routine in the interface section has no caller in this project

A sample of a rule of your own (a query on the index). Nothing calls `OldPrice` any more, but everybody who changes the prices still reads and repairs it. Put the folder of your units into the query.

Default: OFF, hint.

**Wrong**

```pascal
unit PriceService;

interface

function NetPrice(APrice: Integer): Integer;
function OldPrice(APrice: Integer): Integer;
function GrossPrice(APrice: Integer): Integer;

implementation

function NetPrice(APrice: Integer): Integer;
begin
  Result := APrice - APrice div 10;
end;

function OldPrice(APrice: Integer): Integer;
begin
  Result := APrice - APrice div 20;
end;

function GrossPrice(APrice: Integer): Integer;
begin
  Result := NetPrice(APrice) * 6 div 5;
end;

end.
```

**Right**

```pascal
unit PriceService;

interface

function GrossPrice(APrice: Integer): Integer;

implementation

function NetPrice(APrice: Integer): Integer;
begin
  Result := APrice - APrice div 10;
end;

function GrossPrice(APrice: Integer): Integer;
begin
  Result := NetPrice(APrice) * 6 div 5;
end;

end.
```

## redundant-as-tobject

Redundant 'as TObject' cast - every Delphi object is already a TObject

Every class instance already is a TObject. The cast adds nothing and makes the reader look for a reason.

Default: ON, info. The code uses `System.Generics.Collections`.

**Wrong**

```pascal
procedure Remember(AList: TList<TObject>; AItem: TInterfacedObject);
begin
  AList.Add(AItem as TObject);
end;
```

**Right**

```pascal
procedure Remember(AList: TList<TObject>; AItem: TInterfacedObject);
begin
  AList.Add(AItem);
end;
```

**Delphi 5**

Delphi 5 has no TList<T>; use TList or TObjectList.

## redundant-cast

Cast of a value to the type it already has (no-op); with a 1.44 index (ref\_types) also T(a.b), T(F(x)) and x as T, and the index overrules the per-file type map

A cast to the type the value already has does nothing. It suggests a conversion that is not there and hides a later change of the type.

Default: OFF, hint. The code uses `System.Classes`.

**Wrong**

```pascal
procedure AddHeader(ALines: TStringList);
begin
  TStringList(ALines).Add('[General]');
end;
```

**Right**

```pascal
procedure AddHeader(ALines: TStringList);
begin
  ALines.Add('[General]');
end;
```

## redundant-continue-exit

Continue or Exit as the last statement of a loop or routine does nothing -- remove it

Continue as the last statement of a loop, or Exit as the last one of a routine, changes nothing. The reader looks for code that it skips.

Default: OFF, hint.

**Wrong**

```pascal
procedure AddPositive(const AValues: array of Integer; var ATotal: Integer);
var
  Value: Integer;
begin
  for Value in AValues do
  begin
    if Value > 0 then
      Inc(ATotal, Value);
    Continue;
  end;
end;
```

**Right**

```pascal
procedure AddPositive(const AValues: array of Integer; var ATotal: Integer);
var
  Value: Integer;
begin
  for Value in AValues do
    if Value > 0 then
      Inc(ATotal, Value);
end;
```

**Delphi 5**

Delphi 5 has no `for..in` (Delphi 2005 brought it); use a loop from Low to High.

## redundant-not-not

Double negation 'not not X' -- simplify to X.

Two negations cancel each other. Usually one of them is left over from a change, so check which condition was meant.

Default: ON, info.

**Wrong**

```pascal
function CanSave(AModified: Boolean): Boolean;
begin
  Result := not not AModified;
end;
```

**Right**

```pascal
function CanSave(AModified: Boolean): Boolean;
begin
  Result := AModified;
end;
```

## redundant-parentheses

Redundant parentheses around a single term or nested parens

Brackets around a single value or a second pair around the same term add nothing and make the reader count them.

Default: OFF, hint.

**Wrong**

```pascal
function Total(APrice, ATax: Currency): Currency;
begin
  Result := ((APrice + ATax));
end;
```

**Right**

```pascal
function Total(APrice, ATax: Currency): Currency;
begin
  Result := APrice + ATax;
end;
```

## referenced-never-set

Private field is read but never assigned

A private field that is read but never assigned always has its empty value. Often the assignment was forgotten in the constructor.

Default: ON, warning.

**Wrong**

```pascal
type
  TGreeter = class
  private
    FGreeting: string;
  public
    function Greet(const AName: string): string;
  end;

function TGreeter.Greet(const AName: string): string;
begin
  Result := FGreeting + ' ' + AName;
end;
```

**Right**

```pascal
type
  TGreeter = class
  private
    FGreeting: string;
  public
    constructor Create(const AGreeting: string);
    function Greet(const AName: string): string;
  end;

constructor TGreeter.Create(const AGreeting: string);
begin
  inherited Create;
  FGreeting := AGreeting;
end;

function TGreeter.Greet(const AName: string): string;
begin
  Result := FGreeting + ' ' + AName;
end;
```

## unconnected-control

Input control that has no event, no Action, no binding and no code reference

The user ticks Whole words, and the search does not know it: no line of the program reads the box.

Default: OFF, warning. The code uses `Vcl.Forms, Vcl.StdCtrls`.

**Wrong**

```pascal
type
  TSearchForm = class(TForm)
    WholeWordsBox: TCheckBox;
  public
    function FindOptions: string;
  end;

{$R *.dfm}

function TSearchForm.FindOptions: string;
begin
  Result := 'all';
end;
```

```dfm
object SearchForm: TSearchForm
  object WholeWordsBox: TCheckBox
    Caption = 'Whole words'
  end
end
```

**Right**

```pascal
type
  TSearchForm = class(TForm)
    WholeWordsBox: TCheckBox;
  public
    function FindOptions: string;
  end;

{$R *.dfm}

function TSearchForm.FindOptions: string;
begin
  Result := 'all';
  if WholeWordsBox.Checked then
    Result := 'whole words';
end;
```

```dfm
object SearchForm: TSearchForm
  object WholeWordsBox: TCheckBox
    Caption = 'Whole words'
  end
end
```

## unneeded-forward-declaration

Forward declaration that is not needed

A forward declaration of a routine or class that is declared before its first use anyway is one more place to keep in step.

Default: OFF, hint.

**Wrong**

```pascal
type
  TNode = class;

  TNode = class
    Next: TNode;
  end;
```

**Right**

```pascal
type
  TNode = class
    Next: TNode;
  end;
```

## unused-label

A label declared in a `label` section that no goto of the unit jumps to

A label that no goto jumps to is a leftover. The reader looks for a jump that does not exist.

Default: ON, hint.

**Wrong**

```pascal
procedure Reset(var ACount: Integer);
label
  Done;
begin
  ACount := 0;
end;
```

**Right**

```pascal
procedure Reset(var ACount: Integer);
begin
  ACount := 0;
end;
```

## unused-local

Local variable is never used

A local variable that is never used is left over from a change, or the code that should use it is missing.

Default: ON, hint.

**Wrong**

```pascal
function Total(APrice, ACount: Integer): Integer;
var
  Discount: Integer;
begin
  Result := APrice * ACount;
end;
```

**Right**

```pascal
function Total(APrice, ACount: Integer): Integer;
begin
  Result := APrice * ACount;
end;
```

## unused-loop-variable

for-loop counter is never used in the body -- the loop only repeats; check the intent

A counter that the body never uses often means that the body should use it, for example to pick an element.

Default: OFF, hint.

**Wrong**

```pascal
procedure PrintAll(const ANames: array of string);
var
  I: Integer;
begin
  for I := 0 to High(ANames) do
    Writeln(ANames[0]);
end;
```

**Right**

```pascal
procedure PrintAll(const ANames: array of string);
var
  I: Integer;
begin
  for I := 0 to High(ANames) do
    Writeln(I + 1, '. ', ANames[I]);
end;
```

## unused-parameter

Parameter is never used

The caller takes care to pass a value that changes nothing. Either the code forgot it or the parameter can go.

Default: ON, warning.

**Wrong**

```pascal
function Total(APrice, ACount, ADiscount: Integer): Integer;
begin
  Result := APrice * ACount;
end;
```

**Right**

```pascal
function Total(APrice, ACount, ADiscount: Integer): Integer;
begin
  Result := APrice * ACount - ADiscount;
end;
```

## unused-type-parameter

A generic type parameter that nothing uses

A type parameter that nothing uses forces every caller to name a type that changes nothing.

Default: ON, warning.

**Wrong**

```pascal
type
  TCounter<T> = class
    Count: Integer;
  end;
```

**Right**

```pascal
type
  TCounter = class
    Count: Integer;
  end;
```

**Delphi 5**

Delphi 5 has no generics (Delphi 2009 brought them).

## useless-format

Format('%s', \[X]) just converts X to a string -- use X directly (or a string conversion) instead of formatting.

Format with only '%s' returns the string unchanged. It costs time and hides that nothing is formatted.

Default: ON, info. The code uses `System.SysUtils`.

**Wrong**

```pascal
function Title(const AName: string): string;
begin
  Result := Format('%s', [AName]);
end;
```

**Right**

```pascal
function Title(const AName: string): string;
begin
  Result := AName;
end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
