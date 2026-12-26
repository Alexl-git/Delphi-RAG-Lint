---
rule: fan-out
scope: project
config: {"thresholds": {"fan-out": 2}}
---

# fan-out

The class knows all the others, so a change in any of them can break it, and a test needs them all. The example uses a low limit; the rule reports from twenty classes on. Ask for one thing that can print.

## Wrong

```pascal
type
  TPrinter = class
  public
    Name: string;
  end;

  TScanner = class
  public
    Name: string;
  end;

  TPlotter = class
  public
    Name: string;
  end;

  TOffice = class
  public
    procedure Print(APrinter: TPrinter; AScanner: TScanner; APlotter: TPlotter);
  end;

procedure TOffice.Print(APrinter: TPrinter; AScanner: TScanner; APlotter: TPlotter);
begin
  Writeln(APrinter.Name, AScanner.Name, APlotter.Name);
end;
```

## Right

```pascal
type
  TDevice = class
  public
    Name: string;
  end;

  TOffice = class
  public
    procedure Print(const ADevices: array of TDevice);
  end;

procedure TOffice.Print(const ADevices: array of TDevice);
var
  Device: TDevice;
begin
  for Device in ADevices do
    Writeln(Device.Name);
end;
```

## Delphi 5

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.
