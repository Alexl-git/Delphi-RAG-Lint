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

Default: ON, info.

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

Default: ON, hint.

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

## compiler-magic-comments

TODO/FIXME/HACK comment, or raise ENotImplemented -- unfinished work, track in issue tracker

A TODO in the code is seen by whoever happens to open the unit. Do it now, or write it where the team plans its work.

Default: ON, info. The code uses `System.Classes`.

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

Default: ON, hint. The code uses `System.Classes, Vcl.Controls`.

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

Every + may copy the whole text once more. With a hundred lines nobody notices, with a hundred thousand the program stands still.

Default: ON, info. The code uses `System.SysUtils, System.Classes`.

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

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
