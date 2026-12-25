---
rule: writeln-in-gui-app
scope: project
---

# writeln-in-gui-app

A program with windows has no console. Writeln raises an I/O error (105) there, and the total is never shown.

## Wrong

```pascal Shop.Prices.pas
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

```pascal Shop.dpr
program Shop;

uses
  Vcl.Forms,
  Shop.Prices in 'Shop.Prices.pas';

begin
  Application.Initialize;
  ShowTotal(Application.MainForm, 2);
end.
```

## Right

```pascal Shop.Prices.pas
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

```pascal Shop.dpr
program Shop;

uses
  Vcl.Forms,
  Shop.Prices in 'Shop.Prices.pas';

begin
  Application.Initialize;
  ShowTotal(Application.MainForm, 2);
end.
```

## Delphi 5

ToString of a number came with Delphi XE3. In older versions use IntToStr.
