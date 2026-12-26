---
rule: fan-in
scope: project
config: {"thresholds": {"fan-in": 2}}
---

# fan-in

Everything depends on this class, so every change to it can break everything. The example uses a low limit; the rule reports from twenty classes on. Classes that need only one value should get that value.

## Wrong

```pascal
type
  TSettings = class
  strict private
    FTitle: string;
  public
    property Title: string read FTitle write FTitle;
  end;

  TOrderPrinter = class
  public
    procedure Print(ASettings: TSettings);
  end;

  TOfferPrinter = class
  public
    procedure Print(ASettings: TSettings);
  end;

  TLabelPrinter = class
  public
    procedure Print(ASettings: TSettings);
  end;

procedure TOrderPrinter.Print(ASettings: TSettings);
begin
  Writeln('Order: ', ASettings.Title);
end;

procedure TOfferPrinter.Print(ASettings: TSettings);
begin
  Writeln('Offer: ', ASettings.Title);
end;

procedure TLabelPrinter.Print(ASettings: TSettings);
begin
  Writeln('Label: ', ASettings.Title);
end;
```

## Right

```pascal
type
  TSettings = class
  strict private
    FTitle: string;
  public
    property Title: string read FTitle write FTitle;
  end;

  TOrderPrinter = class
  public
    procedure Print(const ATitle: string);
  end;

  TOfferPrinter = class
  public
    procedure Print(const ATitle: string);
  end;

  TLabelPrinter = class
  public
    procedure Print(const ATitle: string);
  end;

procedure TOrderPrinter.Print(const ATitle: string);
begin
  Writeln('Order: ', ATitle);
end;

procedure TOfferPrinter.Print(const ATitle: string);
begin
  Writeln('Offer: ', ATitle);
end;

procedure TLabelPrinter.Print(const ATitle: string);
begin
  Writeln('Label: ', ATitle);
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
