# Rule examples: metrics

All groups: [Rule examples](Rule-Examples).

## deep-inheritance

Class inheritance is too deep (DIT)

Who wants to know what Draw does reads eight classes. A change at the top moves all of them, and nobody can foresee how. Give the class the parts it needs instead of one more ancestor.

Default: ON, info.

**Wrong**

```pascal
type
  TItem = class
  end;

  TNamedItem = class(TItem)
  end;

  TColoredItem = class(TNamedItem)
  end;

  TFramedItem = class(TColoredItem)
  end;

  TScaledItem = class(TFramedItem)
  end;

  TRotatedItem = class(TScaledItem)
  end;

  TShadowItem = class(TRotatedItem)
  end;

  TPrintedItem = class(TShadowItem)
  end;
```

**Right**

```pascal
type
  TItemStyle = record
    Name: string;
    Color: Integer;
    Scale: Double;
    Angle: Double;
    HasFrame: Boolean;
    HasShadow: Boolean;
  end;

  TItem = class
  strict private
    FStyle: TItemStyle;
  public
    property Style: TItemStyle read FStyle write FStyle;
  end;

  TPrintedItem = class(TItem)
  end;
```

## fan-in

Class is referenced by too many other classes (afferent coupling Ca)

Everything depends on this class, so every change to it can break everything. The example uses a low limit; the rule reports from twenty classes on. Classes that need only one value should get that value. Checked with this lint configuration: `{"thresholds": {"fan-in": 2}}`.

Default: OFF, info.

**Wrong**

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

**Right**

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

## fan-out

Class depends on too many other classes (efferent coupling Ce; aliases CBO)

The class knows all the others, so a change in any of them can break it, and a test needs them all. The example uses a low limit; the rule reports from twenty classes on. Ask for one thing that can print. Checked with this lint configuration: `{"thresholds": {"fan-out": 2}}`.

Default: OFF, info.

**Wrong**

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

**Right**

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

## too-many-children

Class has too many direct subclasses (NOC)

A base class with very many direct subclasses is hard to change: every change has to be checked against all of them. Often an intermediate class or an interface is missing.

Default: ON, info.

**Wrong**

```pascal
type
  TCommand = class end;
  TOpen = class(TCommand) end;
  TSave = class(TCommand) end;
  TClose = class(TCommand) end;
  TPrint = class(TCommand) end;
  TCopy = class(TCommand) end;
  TPaste = class(TCommand) end;
  TCut = class(TCommand) end;
  TUndo = class(TCommand) end;
  TRedo = class(TCommand) end;
  TFind = class(TCommand) end;
  TReplace = class(TCommand) end;
```

**Right**

```pascal
type
  TCommand = class end;
  TFileCommand = class(TCommand) end;
  TEditCommand = class(TCommand) end;
  TOpen = class(TFileCommand) end;
  TSave = class(TFileCommand) end;
  TClose = class(TFileCommand) end;
  TPrint = class(TFileCommand) end;
  TCopy = class(TEditCommand) end;
  TPaste = class(TEditCommand) end;
  TCut = class(TEditCommand) end;
  TUndo = class(TEditCommand) end;
  TRedo = class(TEditCommand) end;
  TFind = class(TEditCommand) end;
  TReplace = class(TEditCommand) end;
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
