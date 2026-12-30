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

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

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

**Delphi 5**

`strict private` came with Delphi 2005. In older versions write `private`.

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

**Delphi 5**

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array.

## high-coupling

Class is coupled to too many other classes (CBO)

A class that knows many other classes changes whenever one of them changes. It cannot be tested without building all of them. The default limit is 20 classes; the example sets it to 3. Checked with this lint configuration: `{"thresholds": {"high-coupling": 3}}`.

Default: ON, info.

**Wrong**

```pascal
type
  TCustomers = class
    procedure Show;
  end;
  TArticles = class
    procedure Show;
  end;
  TPrices = class
    procedure Show;
  end;
  TTaxes = class
    procedure Show;
  end;

  TOrderScreen = class
  private
    FCustomers: TCustomers;
    FArticles: TArticles;
    FPrices: TPrices;
    FTaxes: TTaxes;
  public
    constructor Create(ACustomers: TCustomers; AArticles: TArticles; APrices: TPrices; ATaxes: TTaxes);
    procedure Show;
  end;

procedure TCustomers.Show;
begin
  Writeln('customers');
end;

procedure TArticles.Show;
begin
  Writeln('articles');
end;

procedure TPrices.Show;
begin
  Writeln('prices');
end;

procedure TTaxes.Show;
begin
  Writeln('taxes');
end;

constructor TOrderScreen.Create(ACustomers: TCustomers; AArticles: TArticles; APrices: TPrices; ATaxes: TTaxes);
begin
  inherited Create;
  FCustomers := ACustomers;
  FArticles := AArticles;
  FPrices := APrices;
  FTaxes := ATaxes;
end;

procedure TOrderScreen.Show;
begin
  FCustomers.Show;
  FArticles.Show;
  FPrices.Show;
  FTaxes.Show;
end;
```

**Right**

```pascal
type
  IOrderView = interface
    ['{6D1F1E0A-3C0B-4C5E-9B2B-1C7E0D5A4F11}']
    procedure Show;
  end;

  TOrderScreen = class
  private
    FView: IOrderView;
  public
    constructor Create(const AView: IOrderView);
    procedure Show;
  end;

constructor TOrderScreen.Create(const AView: IOrderView);
begin
  inherited Create;
  FView := AView;
end;

procedure TOrderScreen.Show;
begin
  FView.Show;
end;
```

## high-response

Class response set is too large (RFC)

The more routines a class can set off, the more paths a test has to cover and a reader has to follow. The number is the methods of the class plus the different routine names they call, with or without parentheses (`N := List.Total;` counts since 2.8). Reading a property is not a call. The default limit is much higher; the example sets it to 5. Checked with this lint configuration: `{"thresholds": {"high-response": 5}}`.

Default: OFF, info.

**Wrong**

```pascal
type
  TCustomers = class
    procedure Load;
  end;
  TArticles = class
    procedure Sort;
  end;
  TPrices = class
    procedure Check;
  end;
  TTaxes = class
    procedure Compute;
  end;

  TOrderScreen = class
  private
    FCustomers: TCustomers;
    FArticles: TArticles;
    FPrices: TPrices;
    FTaxes: TTaxes;
  public
    constructor Create(ACustomers: TCustomers; AArticles: TArticles; APrices: TPrices; ATaxes: TTaxes);
    procedure Show;
  end;

procedure TCustomers.Load;
begin
  Writeln('customers');
end;

procedure TArticles.Sort;
begin
  Writeln('articles');
end;

procedure TPrices.Check;
begin
  Writeln('prices');
end;

procedure TTaxes.Compute;
begin
  Writeln('taxes');
end;

constructor TOrderScreen.Create(ACustomers: TCustomers; AArticles: TArticles; APrices: TPrices; ATaxes: TTaxes);
begin
  inherited Create;
  FCustomers := ACustomers;
  FArticles := AArticles;
  FPrices := APrices;
  FTaxes := ATaxes;
end;

procedure TOrderScreen.Show;
begin
  FCustomers.Load;
  FArticles.Sort;
  FPrices.Check;
  FTaxes.Compute;
end;
```

**Right**

```pascal
type
  IOrderView = interface
    ['{6D1F1E0A-3C0B-4C5E-9B2B-1C7E0D5A4F11}']
    procedure Show;
  end;

  TOrderScreen = class
  private
    FView: IOrderView;
  public
    constructor Create(const AView: IOrderView);
    procedure Show;
  end;

constructor TOrderScreen.Create(const AView: IOrderView);
begin
  inherited Create;
  FView := AView;
end;

procedure TOrderScreen.Show;
begin
  FView.Show;
end;
```

## instability

Class instability (I=Ce/(Ca+Ce)) is high -- unstable: depends on many, few depend on it

A class that depends on many others and that nothing depends on changes whenever one of them changes. The rule asks for five or more relations; the example sets the number to 3. Checked with this lint configuration: `{"thresholds": {"instability": 80, "instability-floor": 3}}`.

Default: OFF, info.

**Wrong**

```pascal
type
  TCustomers = class
    procedure Show;
  end;
  TArticles = class
    procedure Show;
  end;
  TPrices = class
    procedure Show;
  end;
  TTaxes = class
    procedure Show;
  end;

  TOrderScreen = class
  private
    FCustomers: TCustomers;
    FArticles: TArticles;
    FPrices: TPrices;
    FTaxes: TTaxes;
  public
    constructor Create(ACustomers: TCustomers; AArticles: TArticles; APrices: TPrices; ATaxes: TTaxes);
    procedure Show;
  end;

procedure TCustomers.Show;
begin
  Writeln('customers');
end;

procedure TArticles.Show;
begin
  Writeln('articles');
end;

procedure TPrices.Show;
begin
  Writeln('prices');
end;

procedure TTaxes.Show;
begin
  Writeln('taxes');
end;

constructor TOrderScreen.Create(ACustomers: TCustomers; AArticles: TArticles; APrices: TPrices; ATaxes: TTaxes);
begin
  inherited Create;
  FCustomers := ACustomers;
  FArticles := AArticles;
  FPrices := APrices;
  FTaxes := ATaxes;
end;

procedure TOrderScreen.Show;
begin
  FCustomers.Show;
  FArticles.Show;
  FPrices.Show;
  FTaxes.Show;
end;
```

**Right**

```pascal
type
  IOrderView = interface
    ['{6D1F1E0A-3C0B-4C5E-9B2B-1C7E0D5A4F11}']
    procedure Show;
  end;

  TOrderScreen = class
  private
    FView: IOrderView;
  public
    constructor Create(const AView: IOrderView);
    procedure Show;
  end;

constructor TOrderScreen.Create(const AView: IOrderView);
begin
  inherited Create;
  FView := AView;
end;

procedure TOrderScreen.Show;
begin
  FView.Show;
end;
```

## low-cohesion

Class methods lack cohesion (LCOM4)

The methods use separate fields and do not call each other. Two classes share one name, and every change to one touches the file of the other. The default limit is high; the example allows one group of methods. Checked with this lint configuration: `{"thresholds": {"low-cohesion": 1}}`.

Default: OFF, info.

**Wrong**

```pascal
type
  TTools = class
  private
    FHits: Integer;
    FTitle: string;
  public
    function Count: Integer;
    function Title: string;
  end;

function TTools.Count: Integer;
begin
  Inc(FHits);
  Result := FHits;
end;

function TTools.Title: string;
begin
  FTitle := Copy(FTitle, 1, 40);
  Result := FTitle;
end;
```

**Right**

```pascal
type
  THitCounter = class
  private
    FHits: Integer;
  public
    function Count: Integer;
  end;

  TCaption = class
  private
    FTitle: string;
  public
    function Title: string;
  end;

function THitCounter.Count: Integer;
begin
  Inc(FHits);
  Result := FHits;
end;

function TCaption.Title: string;
begin
  FTitle := Copy(FTitle, 1, 40);
  Result := FTitle;
end;
```

## too-many-children

Class has too many direct subclasses (NOC)

A base class with very many direct subclasses is hard to change: every change has to be checked against all of them. Often an intermediate class or an interface is missing.

Default: OFF, info.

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
