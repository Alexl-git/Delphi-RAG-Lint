---
rule: high-response
scope: project
config: {"thresholds": {"high-response": 5}}
---

# high-response

The more routines a class can set off, the more paths a test has to cover and a reader has to follow. The number is the methods of the class plus the different routine names they call, with or without parentheses (`N := List.Total;` counts since 2.8). Reading a property is not a call. The default limit is much higher; the example sets it to 5.

## Wrong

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

## Right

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
