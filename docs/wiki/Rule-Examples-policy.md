# Rule examples: policy

All groups: [Rule examples](Rule-Examples).

## contract-unit-declares-class

Contract unit (Intf / Interfaces / Contracts) declares a class

Who uses the interface gets the class with it, creates it directly, and the two can never be exchanged. The class stays in a unit of its own.

Default: OFF, info.

**Wrong**

```pascal
unit Shop.Contracts;

interface

type
  IPrinter = interface
    ['{E3C5D7F9-2B4A-4C6D-9E8F-0A1B2C3D4E01}']
    procedure Print(const AText: string);
  end;

  TPrinter = class(TInterfacedObject, IPrinter)
  public
    procedure Print(const AText: string);
  end;

implementation

procedure TPrinter.Print(const AText: string);
begin
  Writeln(AText);
end;

end.
```

**Right**

```pascal
unit Shop.Contracts;

interface

type
  IPrinter = interface
    ['{E3C5D7F9-2B4A-4C6D-9E8F-0A1B2C3D4E01}']
    procedure Print(const AText: string);
  end;

implementation

end.
```

```pascal
unit Printers;

interface

uses
  Shop.Contracts;

type
  TPrinter = class(TInterfacedObject, IPrinter)
  public
    procedure Print(const AText: string);
  end;

implementation

procedure TPrinter.Print(const AText: string);
begin
  Writeln(AText);
end;

end.
```

## disallowed-dfm-property

Form-file property forbidden by the project policy table (disallowed.dfm\_properties, or disallowed.names entries starting dfm:)

The team agreed that all text follows the font of the form, so that one change reaches every label. This label has its own setting: after the next change of the font it is the one that looks old. A list of forbidden properties in the lint configuration finds it before anybody sees it. Checked with this lint configuration: `{"disallowed": {"dfm_properties": [{"name": "*.ParentFont=False", "reason": "all text follows the font of the form"}]}}`.

Default: ON, warning.

**Wrong**

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  object TotalLabel: TLabel
    Caption = 'Total'
    ParentFont = False
  end
end
```

**Right**

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  object TotalLabel: TLabel
    Caption = 'Total'
  end
end
```

## disallowed-method

Call to a method the project configuration disallows -- see the configured reason

A rule of the team belongs into the configuration, not into a document. Here the team does not want Sleep, because nobody can wake the program up; an event can be signalled. Checked with this lint configuration: `{"disallowed": {"methods": [{"name": "Sleep", "reason": "use an event with a timeout"}]}}`.

Default: ON, warning. The code uses `Winapi.Windows`.

**Wrong**

```pascal
procedure WaitForPrinter;
const
  OneSecond = 1000;
begin
  Sleep(OneSecond);
end;
```

**Right**

```pascal
procedure WaitForPrinter(AReady: THandle);
const
  OneSecond = 1000;
begin
  if WaitForSingleObject(AReady, OneSecond) <> WAIT_OBJECT_0 then
    Writeln('The printer is not ready');
end;
```

## disallowed-name

Use of an identifier the project configuration disallows -- see the configured reason

A rule of the team belongs into the configuration, not into a document. Here the team does not want the name Tmp, because it says nothing. Checked with this lint configuration: `{"disallowed": {"names": [{"name": "Tmp", "reason": "say what the value is"}]}}`.

Default: ON, warning.

**Wrong**

```pascal
procedure Exchange(var AFirst, ASecond: Integer);
var
  Tmp: Integer;
begin
  Tmp := AFirst;
  AFirst := ASecond;
  ASecond := Tmp;
end;
```

**Right**

```pascal
procedure Exchange(var AFirst, ASecond: Integer);
var
  OldFirst: Integer;
begin
  OldFirst := AFirst;
  AFirst := ASecond;
  ASecond := OldFirst;
end;
```

## disallowed-type

Use of a type the project configuration disallows -- see the configured reason

A rule of the team belongs into the configuration, not into a document. Here the team does not want the old TObjectList, because every read needs a cast; the generic list knows what it holds. Checked with this lint configuration: `{"disallowed": {"types": [{"name": "TObjectList", "reason": "use TObjectList<T>, it knows its type"}]}}`.

Default: ON, warning. The code uses `System.Generics.Collections, System.Contnrs`.

**Wrong**

```pascal
function CountOf(AItems: System.Contnrs.TObjectList): Integer;
begin
  Result := AItems.Count;
end;
```

**Right**

```pascal
function CountOf(AItems: TList<TObject>): Integer;
begin
  Result := AItems.Count;
end;
```

**Delphi 5**

The generic lists came with Delphi 2009. In older versions use TObjectList of the unit Contnrs or TList of the unit Classes, with a type cast on reading.

## file-header

File does not start with the configured header (lint config key header, else drag-lint-header.txt)

A file without the agreed header lacks the copyright and licence notice that the team or a customer requires. Checked with this lint configuration: `{"header": "// Copyright (c) Example Ltd."}`.

Default: OFF, hint.

**Wrong**

```text
unit Orders;

interface

const
  MaxLines = 100;

implementation

end.
```

**Right**

```text
// Copyright (c) Example Ltd.
unit Orders;

interface

const
  MaxLines = 100;

implementation

end.
```

## font-file-shipped

A font file is linked into the program ($R), loaded by it (AddFontResource) or installed by its setup script: a font that comes with Windows may not be redistributed, any other needs a licence that allows it

The program brings a copy of a font that comes with Windows. Microsoft's font FAQ says that you may not redistribute the Windows fonts. Naming the installed font is fine, and it is on the PC already. This is not legal advice.

Default: OFF, warning. The code uses `Winapi.Windows, System.SysUtils, Vcl.Graphics`.

**Wrong**

```pascal
procedure UseReportFont(AFont: TFont);
begin
  if AddFontResource(PChar(ExtractFilePath(ParamStr(0)) + 'fonts\verdana.ttf')) = 0 then
    RaiseLastOSError;
  AFont.Name := 'Verdana';
end;
```

**Right**

```pascal
procedure UseReportFont(AFont: TFont);
begin
  AFont.Name := 'Verdana';
end;
```

## source-non-ascii

Source byte that is not 7-bit ASCII (policy for ASCII-only code bases), one finding per line, and a byte order mark

The file is read with the code page of the computer that opens it. Somewhere else the character becomes another one. With its number it is the same everywhere.

Default: OFF, hint.

**Wrong**

```pascal
const
  GreenText = 'gr[ue]n';
```

**Right**

```pascal
const
  GreenText = 'gr'#$00FC'n';
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
