---
rule: component-palette-icon
units: System.Classes, Vcl.Controls
no-proof: the picture is a binary file
---

# component-palette-icon

The component appears on the tool palette with the grey standard picture. The user looks for it by its name, if he finds it at all. The picture is a bitmap with the name of the class, 24 x 24 pixels, in a .dcr file beside the unit.

## Wrong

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

## Right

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
