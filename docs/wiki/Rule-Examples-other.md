# Rule examples: other

All groups: [Rule examples](Rule-Examples).

## application-terminate-in-library

Application.Terminate in a unit may end the application -- callers outside the main form cannot see it.

A unit that does the work should not decide that the program ends. The caller cannot save anything, cannot show a message, and a test program ends in the middle of the tests.

Default: ON, warning. The code uses `System.SysUtils, Vcl.Forms`.

**Wrong**

```pascal
procedure CheckLicence(const AFileName: string);
begin
  if not FileExists(AFileName) then
    Application.Terminate;
end;
```

**Right**

```pascal
type
  ELicenceError = class(Exception);

procedure CheckLicence(const AFileName: string);
begin
  if not FileExists(AFileName) then
    raise ELicenceError.Create('No licence file: ' + AFileName);
end;
```

## approx-constant

Literal approximates a well-known constant (Pi, E, Sqrt(2), Ln(2), golden ratio) -- use the named constant from System.Math/System for full precision.

A constant typed by hand is less exact than the one the compiler knows, and a wrong digit is hard to see. Pi has a name.

Default: ON, info.

**Wrong**

```pascal
function CircleArea(ARadius: Double): Double;
begin
  Result := 3.14159 * ARadius * ARadius;
end;
```

**Right**

```pascal
function CircleArea(ARadius: Double): Double;
begin
  Result := Pi * ARadius * ARadius;
end;
```

## assert-call

Assert without a message argument -- add a second argument describing the failure.

When the test fails at the customer, "Assertion failure" and a line number is all you get. One sentence says what went wrong.

Default: OFF, info.

**Wrong**

```pascal
procedure SetPageSize(ARows: Integer);
begin
  Assert(ARows > 0);
  Writeln(ARows);
end;
```

**Right**

```pascal
procedure SetPageSize(ARows: Integer);
begin
  Assert(ARows > 0, 'SetPageSize: the number of rows must be positive');
  Writeln(ARows);
end;
```

## checks-disabled-directive

Compiler safety directive switched off ({$R-} / {$Q-} / {$J+}) -- range/overflow checks stay off for the rest of the unit; scope it with {$R+} afterwards or document why.

The switch stays off until the end of the unit. The checksum needs that, but all code below it loses its overflow check too, and nobody notices. Calculate with a larger type and cut off on purpose.

Default: OFF, hint.

**Wrong**

```pascal
{$Q-}
function Checksum(const AData: array of Byte): Cardinal;
const
  Factor = 31;
var
  Item: Byte;
begin
  Result := 0;
  for Item in AData do
    Result := Result * Factor + Item;
end;
```

**Right**

```pascal
function Checksum(const AData: array of Byte): Cardinal;
const
  Factor = 31;
var
  Item: Byte;
begin
  Result := 0;
  for Item in AData do
    Result := (UInt64(Result) * Factor + Item) and High(Cardinal);
end;
```

**Delphi 5**

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.

## compiler-magic-comments

TODO/FIXME/HACK comment, or raise ENotImplemented -- unfinished work, track in issue tracker

A TODO in the code is seen by whoever happens to open the unit. Do it now, or write it where the team plans its work.

Default: OFF, info. The code uses `System.Classes`.

**Wrong**

```pascal
procedure AddName(ANames: TStrings; const AName: string);
begin
  // TODO: skip empty names
  ANames.Add(AName);
end;
```

**Right**

```pascal
procedure AddName(ANames: TStrings; const AName: string);
begin
  if AName <> '' then
    ANames.Add(AName);
end;
```

## component-palette-icon

Registered component has no palette bitmap in the .dcr / .res the unit includes

The component appears on the tool palette with the grey standard picture. The user looks for it by its name, if he finds it at all. The picture is a bitmap with the name of the class, 24 x 24 pixels, in a .dcr file beside the unit.

Default: OFF, hint. The code uses `System.Classes, Vcl.Controls`.

**Wrong**

```pascal
unit Gauges;

interface

uses
  System.Classes, Vcl.Controls;

type
  TGauge = class(TGraphicControl)
  end;

procedure Register;

implementation

procedure Register;
begin
  RegisterComponents('Instruments', [TGauge]);
end;

end.
```

**Right**

```pascal
unit Gauges;

interface

uses
  System.Classes, Vcl.Controls;

type
  TGauge = class(TGraphicControl)
  end;

procedure Register;

implementation

{$R Gauges.dcr} // holds a bitmap with the name TGAUGE

procedure Register;
begin
  RegisterComponents('Instruments', [TGauge]);
end;

end.
```

## concat-in-loop

S := S + X inside a loop is O(n^2) -- each '+' allocates a new string. Accumulate with TStringList or use string.Join.

Every + may copy the whole text once more. With a hundred lines nobody notices, with a hundred thousand the program stands still.  The rule means text only. An append to a dynamic array (`Rows := Rows + More`) copies too, but `TStringBuilder` is no answer there, so arrays are not reported (2.10). An array type that is declared in another unit is known only with an index.

Default: OFF, info. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
function JoinLines(ALines: TStrings): string;
var
  Line: string;
begin
  Result := '';
  for Line in ALines do
    Result := Result + Line + ';';
end;
```

**Right**

```pascal
function JoinLines(ALines: TStrings): string;
var
  Line: string;
  Text: TStringBuilder;
begin
  Text := TStringBuilder.Create;
  try
    for Line in ALines do
      Text.Append(Line).Append(';');
    Result := Text.ToString;
  finally
    Text.Free;
  end;
end;
```

**Delphi 5**

TStringBuilder came with Delphi 2009. In older versions add the parts to a TStringList and read its text.

## directive-not-restored

A compiler switch ({$POINTERMATH ON}, {$B+}, {$H-} ...; 14 switches, long, short and compound forms) set to a non-default value after the first routine of the implementation and never set back later in the file. R / Q / J, WARN / WARNINGS / HINTS and project-dependent switches belong to checks-disabled-directive and warnings-off-not-restored. Restore the default

The switch is needed for one routine and stays on for the rest of the file. Pointer arithmetic then compiles in places where it is a mistake.

Default: OFF, hint.

**Wrong**

```pascal
procedure ClearFirst;
begin
  Writeln('ready');
end;

{$POINTERMATH ON}
function SecondOf(AValues: PInteger): Integer;
begin
  Result := AValues[1];
end;
```

**Right**

```pascal
procedure ClearFirst;
begin
  Writeln('ready');
end;

{$POINTERMATH ON}
function SecondOf(AValues: PInteger): Integer;
begin
  Result := AValues[1];
end;
{$POINTERMATH OFF}
```

## dunitx-expected-exception-without-fail

A \[Test] method that catches a typed exception without an Assert.Fail in the try part, a re-raise, or a flag read afterwards: the test passes when nothing is raised

When StrToInt accepts the text one day, no exception comes, and the test is green all the same. WillRaise fails when nothing is raised.

Default: OFF, warning. The code uses `System.SysUtils, DUnitX.TestFramework`.

**Wrong**

```pascal
type
  [TestFixture]
  TNumberTest = class
  public
    [Test]
    procedure RefusesLetters;
  end;

procedure TNumberTest.RefusesLetters;
begin
  try
    StrToInt('abc');
  except
    on E: EConvertError do
      Assert.IsNotEmpty(E.Message);
  end;
end;
```

**Right**

```pascal
type
  [TestFixture]
  TNumberTest = class
  public
    [Test]
    procedure RefusesLetters;
  end;

procedure TNumberTest.RefusesLetters;
begin
  Assert.WillRaise(
    procedure
    begin
      StrToInt('abc');
    end, EConvertError);
end;
```

## dunitx-test-without-assert

DUnitX test method that checks nothing

The test is green whatever the function returns. It shows only that nothing crashed.

Default: ON, info. The code uses `DUnitX.TestFramework`.

**Wrong**

```pascal
type
  [TestFixture]
  TRoundTest = class
  public
    [Test]
    procedure RoundsUp;
  end;

procedure PrintNumber(ANumber: Integer);
begin
  Writeln(ANumber);
end;

procedure TRoundTest.RoundsUp;
begin
  PrintNumber(Round(1.6));
end;
```

**Right**

```pascal
type
  [TestFixture]
  TRoundTest = class
  public
    [Test]
    procedure RoundsUp;
  end;

procedure TRoundTest.RoundsUp;
begin
  Assert.AreEqual(2, Round(1.6));
end;
```

## halt-in-library

Halt/ExitProcess in a unit ends the whole process from code no caller can see -- raise an exception or return an error and let the main program decide.

Halt inside a unit ends the whole program from a place the caller cannot see. No caller can report the problem, save data or try something else.

Default: OFF, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
procedure CheckConfig(const AFileName: string);
begin
  if not FileExists(AFileName) then
    Halt(1);
end;
```

**Right**

```pascal
type
  EConfigMissing = class(Exception);

procedure CheckConfig(const AFileName: string);
begin
  if not FileExists(AFileName) then
    raise EConfigMissing.Create('Missing configuration: ' + AFileName);
end;
```

## hardcoded-string

String literal with text for people in a statement: use a resourcestring

Text inside a statement cannot be translated and is repeated wherever the same message is needed.

Default: OFF, hint. The code uses `Vcl.Dialogs`.

**Wrong**

```pascal
procedure Warn;
begin
  ShowMessage('The file could not be saved');
end;
```

**Right**

```pascal
resourcestring
  SSaveFailed = 'The file could not be saved';

procedure Warn;
begin
  ShowMessage(SSaveFailed);
end;
```

## inherited-bare

Bare 'inherited' call - verify it invokes the intended ancestor method

A bare inherited calls the method of the same name and signature, if there is one, and does nothing otherwise. After a rename in the base class it is silently empty.

Default: OFF, info.

**Wrong**

```pascal
type
  TBase = class
  public
    procedure Reset;
  end;

  TDevice = class(TBase)
  protected
    FCount: Integer;
  public
    procedure Reset;
  end;

procedure TBase.Reset;
begin
  Writeln('reset');
end;

procedure TDevice.Reset;
begin
  inherited;
  FCount := 0;
end;
```

**Right**

```pascal
type
  TBase = class
  public
    procedure Reset;
  end;

  TDevice = class(TBase)
  protected
    FCount: Integer;
  public
    procedure Reset;
  end;

procedure TBase.Reset;
begin
  Writeln('reset');
end;

procedure TDevice.Reset;
begin
  inherited Reset;
  FCount := 0;
end;
```

## inline-body-after-call

Body of an inline routine stands below a call of it in the same unit: that call is not expanded, and the compiler does not say so

The compiler expands an inline routine only where it has already read the body. Here it makes a normal call in the loop and says nothing about it: the word inline has no effect.

Default: OFF, hint.

**Wrong**

```pascal
unit Steps;

interface

function SquaredSteps(const AValues: array of Double): Double;
function Square(AValue: Double): Double; inline;

implementation

function SquaredSteps(const AValues: array of Double): Double;
var
  Index: Integer;
begin
  Result := 0;
  for Index := 1 to High(AValues) do
    Result := Result + Square(AValues[Index] - AValues[Index - 1]);
end;

function Square(AValue: Double): Double;
begin
  Result := AValue * AValue;
end;

end.
```

**Right**

```pascal
unit Steps;

interface

function SquaredSteps(const AValues: array of Double): Double;
function Square(AValue: Double): Double; inline;

implementation

function Square(AValue: Double): Double;
begin
  Result := AValue * AValue;
end;

function SquaredSteps(const AValues: array of Double): Double;
var
  Index: Integer;
begin
  Result := 0;
  for Index := 1 to High(AValues) do
    Result := Result + Square(AValues[Index] - AValues[Index - 1]);
end;

end.
```

## outputdebugstring

OutputDebugString -- debug output left in code; remove it or guard with {$IFDEF DEBUG}.

Debug output in a release reaches anyone who runs a debug viewer, and it costs time in a loop.

Default: OFF, info.

**Wrong**

```pascal
unit Startup;

interface

procedure OpenSession;

implementation

uses
  Winapi.Windows;

procedure OpenSession;
begin
  OutputDebugString('session opened');
end;

end.
```

**Right**

```pascal
unit Startup;

interface

procedure OpenSession;

implementation

uses
  Winapi.Windows;

procedure OpenSession;
begin
  {$IFDEF DEBUG}
  OutputDebugString('session opened');
  {$ENDIF}
end;

end.
```

## report-memory-leaks-in-release

ReportMemoryLeaksOnShutdown := True outside a positive DEBUG conditional ({$IFDEF DEBUG}, {$IFNDEF RELEASE}, {$IF DEFINED(DEBUG)}): the release build then shows the leak report to the customer. Guard it or assign DebugHook \<> 0

The leak report is for the developer. In a released program the customer gets a box full of addresses when closing.

Default: OFF, hint.

**Wrong**

```pascal
procedure Configure;
begin
  ReportMemoryLeaksOnShutdown := True;
end;
```

**Right**

```pascal
procedure Configure;
begin
  {$IFDEF DEBUG}
  ReportMemoryLeaksOnShutdown := True;
  {$ENDIF}
end;
```

## shared-marker-legacy-shape

Legacy two-slash dl:shared marker: the reader only honours the tag as the FIRST token of its own comment, so this unit reads as UNSHARED and adding a project silently drops the listed ones -- move the tag to the front: // dl:shared A, B // note

The dl:shared tag counts only as the first thing in its own comment. Behind another comment the unit reads as unshared, and adding a project drops the listed ones.

Default: ON, warning.

**Wrong**

```pascal
const
  MaxRetries = 3; // limit for all clients // dl:shared Client, Server
```

**Right**

```pascal
const
  MaxRetries = 3; // dl:shared Client, Server // limit for all clients
```

## todo-comment

Comment starts with an open-work marker (TODO, FIXME)

An open-work note in the source is easily forgotten. A ticket number keeps it in the list of work.

Default: OFF, hint.

**Wrong**

```pascal
procedure Save(var ADirty: Boolean);
begin
  // TODO: handle the error
  ADirty := False;
end;
```

**Right**

```pascal
procedure Save(var ADirty: Boolean);
begin
  // Errors are reported by the caller.
  ADirty := False;
end;
```

## undocumented-check-suppression

Range/overflow checking is switched off with no explaining comment just above -- say why it is safe.

Without a comment nobody knows whether the check was switched off for a reason or to hide an error.

Default: ON, hint.

**Wrong**

```pascal
function Hash(AValue: Cardinal): Cardinal;
const
  FACTOR = 31;
begin
  {$Q-}
  Result := AValue * FACTOR;
  {$Q+}
end;
```

**Right**

```pascal
function Hash(AValue: Cardinal): Cardinal;
const
  FACTOR = 31;
begin
  Result := Cardinal(UInt64(AValue) * FACTOR);
end;
```

## warning-message-off-not-restored

One compiler message switched off ({$WARN X OFF}) between two routines or inside one and not switched back on: it stays off for the rest of the unit

The message was switched off for one routine that calls an old one on purpose. It stays off for the rest of the unit: the next call of a deprecated routine is compiled without a word.

Default: OFF, hint.

**Wrong**

```pascal
unit OldTotals;

interface

function OldTotal(ACount: Integer): Integer; deprecated 'Use Total';
function Total(ACount: Integer): Integer;
function BothAgree(ACount: Integer): Boolean;
function Shown(ACount: Integer): Integer;

implementation

function OldTotal(ACount: Integer): Integer;
begin
  Result := ACount * 2;
end;

function Total(ACount: Integer): Integer;
begin
  Result := ACount + ACount;
end;

{$WARN SYMBOL_DEPRECATED OFF}
function BothAgree(ACount: Integer): Boolean;
begin
  Result := OldTotal(ACount) = Total(ACount);
end;

function Shown(ACount: Integer): Integer;
begin
  Result := OldTotal(ACount) + 1;
end;

end.
```

**Right**

```pascal
unit OldTotals;

interface

function OldTotal(ACount: Integer): Integer; deprecated 'Use Total';
function Total(ACount: Integer): Integer;
function BothAgree(ACount: Integer): Boolean;
function Shown(ACount: Integer): Integer;

implementation

function OldTotal(ACount: Integer): Integer;
begin
  Result := ACount * 2;
end;

function Total(ACount: Integer): Integer;
begin
  Result := ACount + ACount;
end;

{$WARN SYMBOL_DEPRECATED OFF}
function BothAgree(ACount: Integer): Boolean;
begin
  Result := OldTotal(ACount) = Total(ACount);
end;
{$WARN SYMBOL_DEPRECATED DEFAULT}

function Shown(ACount: Integer): Integer;
begin
  Result := Total(ACount) + 1;
end;

end.
```

**Delphi 5**

Delphi 5 has no `$WARN`: only `{$WARNINGS OFF}` and `{$WARNINGS ON}`, for all messages at once.

## writeln-in-source

Direct WriteLn call -- consider a logger.

Writeln in application code is usually a debug line that was left in. A logger can be switched off and keeps the time.

Default: OFF, info. The code uses `System.SysUtils`.

**Wrong**

```pascal
procedure Save(const AName: string);
begin
  WriteLn('saving ' + AName);
end;
```

**Right**

```pascal
procedure Save(const AName: string; ALog: TProc<string>);
begin
  ALog('saving ' + AName);
end;
```

**Delphi 5**

Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
