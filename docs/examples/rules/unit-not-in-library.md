---
rule: unit-not-in-library
no-proof: the rule needs the index of the Delphi library and a search path on the disk
---

# unit-not-in-library

The project compiles only where this search path exists. A unit from another folder belongs to the project, or its folder belongs to the library path of the IDE.

## Wrong

```pascal Shop.dpr
program Shop;

{$APPTYPE CONSOLE}

uses
  Tools.Barcode;  { found only through the search path of this one project }

begin
  Writeln(BarcodeText(12));
end.
```

```pascal Tools.Barcode.pas
unit Tools.Barcode;

interface

function BarcodeText(ANumber: Integer): string;

implementation

uses
  System.SysUtils;

function BarcodeText(ANumber: Integer): string;
begin
  Result := '*' + ANumber.ToString + '*';
end;

end.
```

## Right

```pascal Shop.dpr
program Shop;

{$APPTYPE CONSOLE}

uses
  Tools.Barcode in 'Tools.Barcode.pas';

begin
  Writeln(BarcodeText(12));
end.
```

```pascal Tools.Barcode.pas
unit Tools.Barcode;

interface

function BarcodeText(ANumber: Integer): string;

implementation

uses
  System.SysUtils;

function BarcodeText(ANumber: Integer): string;
begin
  Result := '*' + ANumber.ToString + '*';
end;

end.
```

## Delphi 5

ToString of a number came with Delphi XE3. In older versions use IntToStr.
