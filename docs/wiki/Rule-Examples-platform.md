# Rule examples: platform

All groups: [Rule examples](Rule-Examples).

## asm-without-win64-variant

asm block without a 64-bit variant

In 64-bit programs the first parameter arrives in ECX, not in EAX. The code still compiles, and returns nonsense. Plain Pascal works everywhere; if you really need assembler, put it into $IFDEF CPUX86 and keep the Pascal version for the rest.

Default: ON, warning.

**Wrong**

```pascal
function LowByte(AValue: Cardinal): Cardinal;
asm
  AND EAX, $FF
end;
```

**Right**

```pascal
function LowByte(AValue: Cardinal): Cardinal;
begin
  Result := AValue and $FF;
end;
```

## component-fixed-pixels

Drawing call in a paint / resize routine uses a fixed pixel value -- too small above 96 dpi

Twenty pixels are readable on a normal screen and tiny on a 4K one. ScaleValue turns the number of the design into the number for this screen.

Default: ON, hint. The code uses `Vcl.Controls`.

**Wrong**

```pascal
type
  TBadge = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

procedure TBadge.Paint;
begin
  Canvas.Ellipse(0, 0, 20, 20);
end;
```

**Right**

```pascal
type
  TBadge = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

procedure TBadge.Paint;
begin
  Canvas.Ellipse(0, 0, ScaleValue(20), ScaleValue(20));
end;
```

**Delphi 5**

There is no ScaleValue. Use `MulDiv(20, Screen.PixelsPerInch, 96)`.

## component-hardcoded-color

Paint routine uses a hard-coded colour -- ignores system colours and VCL styles

In a dark style the component stays a white box, and its text is dark on dark. Ask the style for the colour.

Default: OFF, hint. The code uses `Winapi.Windows, Vcl.Controls, Vcl.Graphics, Vcl.Themes`.

**Wrong**

```pascal
type
  TBadge = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

procedure TBadge.Paint;
begin
  Canvas.Brush.Color := RGB(255, 255, 255);
  Canvas.FillRect(ClientRect);
end;
```

**Right**

```pascal
type
  TBadge = class(TCustomControl)
  protected
    procedure Paint; override;
  end;

procedure TBadge.Paint;
begin
  Canvas.Brush.Color := StyleServices.GetSystemColor(clWindow);
  Canvas.FillRect(ClientRect);
end;
```

**Delphi 5**

There are no styles. Use the system colours: `Canvas.Brush.Color := clWindow`.

## control-fixed-bounds

Control bounds set to a fixed pixel value in code -- does not follow screen scaling

The numbers fit the screen of the developer. At 150 percent the button is too small for its text. ScaleValue calculates the size for the real screen.

Default: ON, hint. The code uses `Vcl.StdCtrls`.

**Wrong**

```pascal
procedure PrepareButton(AButton: TButton);
begin
  AButton.Caption := 'Save';
  AButton.Width := 75;
end;
```

**Right**

```pascal
procedure PrepareButton(AButton: TButton);
const
  ButtonWidth = 75;
begin
  AButton.Caption := 'Save';
  AButton.Width := AButton.ScaleValue(ButtonWidth);
end;
```

**Delphi 5**

There is no ScaleValue. Use `MulDiv(ButtonWidth, Screen.PixelsPerInch, 96)`.

## default-encoding-io

TStrings-style LoadFromFile/SaveToFile with no explicit TEncoding -- defaults to the BOM, else ANSI/locale; the TFile text API and TStreamReader/Writer (UTF-8 by default), a type-name receiver and an encoding passed as a call or variable are exempt

Without a second parameter the text is written in the code page of this Windows. On a computer in another country every special letter comes out wrong.

Default: ON, warning. The code uses `System.SysUtils, System.Classes`.

**Wrong**

```pascal
procedure SaveNames(ANames: TStrings; const AFileName: string);
begin
  ANames.SaveToFile(AFileName);
end;
```

**Right**

```pascal
procedure SaveNames(ANames: TStrings; const AFileName: string);
begin
  ANames.SaveToFile(AFileName, TEncoding.UTF8);
end;
```

**Delphi 5**

SaveToFile has no second parameter and always writes the code page of Windows. `UTF8Encode` came with Delphi 6.

## deprecated-rtl-function

Obsolete routine (RTL string helper, TThread.Resume/Suspend) -- use TEncoding / a string() cast / TThread.Start.

Resume was made for debuggers and can start a thread twice or not at all. The compiler warns, and one day the method is gone.

Default: ON, info. The code uses `System.Classes`.

**Wrong**

```pascal
procedure StartWorker(AWorker: TThread);
begin
  AWorker.Resume;
end;
```

**Right**

```pascal
procedure StartWorker(AWorker: TThread);
begin
  AWorker.Start;
end;
```

**Delphi 5**

Start came with Delphi 2010. In older versions Resume is correct for a thread that was created suspended.

## gettickcount-wraparound

GetTickCount wraps after ~49.7 days -- use GetTickCount64 for elapsed-time calculations.

GetTickCount starts again at zero after 49.7 days. A deadline computed with it then expires at once or never, on the server that has run longest.

Default: ON, warning. The code uses `Winapi.Windows`.

**Wrong**

```pascal
function TimedOut(AStart, ATimeoutMs: Cardinal): Boolean;
begin
  Result := GetTickCount - AStart > ATimeoutMs;
end;
```

**Right**

```pascal
function TimedOut(AStart, ATimeoutMs: UInt64): Boolean;
begin
  Result := GetTickCount64 - AStart > ATimeoutMs;
end;
```

**Delphi 5**

GetTickCount64 came with Delphi XE and needs Windows Vista. In Delphi 5 keep both values in Cardinal and compare the difference, never two absolute times.

## inline-assembly

Inline asm block -- not portable across compilers/platforms; prefer Pascal where possible.

Assembler code runs on one processor only and has to be written again for Win64 and other targets.

Default: ON, info.

**Wrong**

```pascal
function Twice(AValue: Integer): Integer;
asm
  add eax, eax
end;
```

**Right**

```pascal
function Twice(AValue: Integer): Integer;
begin
  Result := AValue * 2;
end;
```

## locale-sensitive-conversion

Locale-sensitive conversion without a TFormatSettings -- behaves differently per regional settings; pass an explicit TFormatSettings.

The decimal separator follows the Windows settings. A file written on one machine is then read wrongly, or not at all, on another.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
function ParsePrice(const AText: string): Double;
begin
  Result := StrToFloat(AText);
end;
```

**Right**

```pascal
function ParsePrice(const AText: string): Double;
begin
  Result := StrToFloat(AText, TFormatSettings.Invariant);
end;
```

**Delphi 5**

In Delphi 5 replace the point in the text with DecimalSeparator before the conversion.

## nativeint-truncation

NativeInt/pointer-sized value cast to a 32-bit integer type -- truncates on Win64

On Win64 a NativeInt has 64 bits. The cast keeps 32 of them, and a large size or address comes out wrong.

Default: ON, warning.

**Wrong**

```pascal
function BlockLength(ASize: NativeInt): Integer;
begin
  Result := Integer(ASize);
end;
```

**Right**

```pascal
function BlockLength(ASize: NativeInt): NativeInt;
begin
  Result := ASize;
end;
```

**Delphi 5**

Delphi 5 is 32-bit only and has no NativeInt; keep such casts in one place for a later port.

## pchar-arithmetic

Pointer arithmetic on PChar -- unsafe and platform-specific (pointer size differs Win32/Win64). Use PChar\[N] or string APIs.

Moving a pointer by hand has no bounds. One step too far reads memory that belongs to something else.

Default: ON, warning.

**Wrong**

```pascal
function SecondChar(const AText: string): Char;
var
  P: PChar;
begin
  P := PChar(AText);
  Result := (P + 1)^;
end;
```

**Right**

```pascal
function SecondChar(const AText: string): Char;
begin
  Result := #0;
  if Length(AText) >= 2 then
    Result := AText[2];
end;
```

## registry-hklm-write

Registry write below HKEY\_LOCAL\_MACHINE

A normal user may not write below HKEY_LOCAL_MACHINE. The program then fails on the machine of the customer, although it worked for the administrator who tested it.

Default: ON, info. The code uses `System.Win.Registry, Winapi.Windows`.

**Wrong**

```pascal
procedure SaveLanguage(const AValue: string);
var
  Reg: TRegistry;
begin
  Reg := TRegistry.Create;
  try
    Reg.RootKey := HKEY_LOCAL_MACHINE;
    if Reg.OpenKey('Software\Acme\Editor', True) then
      Reg.WriteString('Language', AValue);
  finally
    Reg.Free;
  end;
end;
```

**Right**

```pascal
procedure SaveLanguage(const AValue: string);
var
  Reg: TRegistry;
begin
  Reg := TRegistry.Create;
  try
    Reg.RootKey := HKEY_CURRENT_USER;
    if Reg.OpenKey('Software\Acme\Editor', True) then
      Reg.WriteString('Language', AValue);
  finally
    Reg.Free;
  end;
end;
```

## sizeof-pointer-assumption

SizeOf(Pointer) compared to a literal -- breaks on Win32 vs Win64. Guard with {$IFDEF WIN64} or compare to SizeOf of a platform-aware type.

A pointer has 4 bytes in Win32 and 8 in Win64. A check against one number breaks in the other build.

Default: ON, warning.

**Wrong**

```pascal
function IsSupported: Boolean;
begin
  Result := SizeOf(Pointer) = 4;
end;
```

**Right**

```pascal
function IsSupported: Boolean;
begin
  Result := SizeOf(Pointer) = SizeOf(NativeInt);
end;
```

## unsafe-string-api

Unsafe PChar string routine -- no length bound. Use System.AnsiStrings or TStringHelper equivalents.

StrCopy does not know how long the target is and writes past its end when the source is longer.

Default: ON, warning. The code uses `System.SysUtils`.

**Wrong**

```pascal
procedure FillName(ATarget: PChar; const AName: string);
begin
  StrCopy(ATarget, PChar(AName));
end;
```

**Right**

```pascal
procedure FillName(ATarget: PChar; ASize: Integer; const AName: string);
begin
  StrLCopy(ATarget, PChar(AName), ASize - 1);
end;
```

## win64-pointer-cast

Pointer cast to a 32-bit integer type -- unsafe on Win64

A pointer has 8 bytes in Win64. An Integer keeps only half of it, and the address is wrong later.

Default: ON, warning.

**Wrong**

```pascal
function Key(AObject: TObject): Integer;
begin
  Result := Integer(AObject);
end;
```

**Right**

```pascal
function Key(AObject: TObject): NativeInt;
begin
  Result := NativeInt(AObject);
end;
```

**Delphi 5**

Delphi 5 is 32-bit only and has no NativeInt (Delphi 2007, usable from 2009); declare your own type for pointer-sized integers.

## writeln-in-gui-app

Write / WriteLn in a program without a console

A program with windows has no console. Writeln raises an I/O error (105) there, and the total is never shown.

Default: ON, warning.

**Wrong**

```pascal
unit Shop.Prices;

interface

uses
  Vcl.Forms;

procedure ShowTotal(AForm: TForm; ACount: Integer);

implementation

procedure ShowTotal(AForm: TForm; ACount: Integer);
begin
  AForm.Caption := 'Total';
  Writeln(ACount * 3);
end;

end.
```

```pascal
program Shop;

uses
  Vcl.Forms,
  Shop.Prices in 'Shop.Prices.pas';

begin
  Application.Initialize;
  ShowTotal(Application.MainForm, 2);
end.
```

**Right**

```pascal
unit Shop.Prices;

interface

uses
  Vcl.Forms;

procedure ShowTotal(AForm: TForm; ACount: Integer);

implementation

uses
  System.SysUtils;

procedure ShowTotal(AForm: TForm; ACount: Integer);
begin
  AForm.Caption := 'Total: ' + (ACount * 3).ToString;
end;

end.
```

```pascal
program Shop;

uses
  Vcl.Forms,
  Shop.Prices in 'Shop.Prices.pas';

begin
  Application.Initialize;
  ShowTotal(Application.MainForm, 2);
end.
```

**Delphi 5**

ToString of a number came with Delphi XE3. In older versions use IntToStr.

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
