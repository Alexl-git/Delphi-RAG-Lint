---
rule: high-coupling
scope: project
config: {"thresholds": {"high-coupling": 3}}
---

# high-coupling

A class that knows many other classes changes whenever one of them changes. It cannot be tested without building all of them. The default limit is 20 classes; the example sets it to 3.

## Wrong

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
