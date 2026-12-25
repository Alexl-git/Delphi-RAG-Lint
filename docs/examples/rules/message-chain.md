---
rule: message-chain
---

# message-chain

The caller depends on every class along the chain. A change to any of them breaks this line, and a nil in the middle is hard to find.

## Wrong

```pascal
type
  TCountry = class
  public
    Name: string;
  end;
  TCity = class
  public
    Country: TCountry;
  end;
  TAddress = class
  public
    City: TCity;
  end;
  TCustomer = class
  public
    Address: TAddress;
  end;
  TOrder = class
  public
    Customer: TCustomer;
  end;

function ShipTo(AOrder: TOrder): string;
begin
  Result := AOrder.Customer.Address.City.Country.Name;
end;
```

## Right

```pascal
type
  TCustomer = class
  private
    FCountryName: string;
  public
    property CountryName: string read FCountryName write FCountryName;
  end;
  TOrder = class
  private
    FCustomer: TCustomer;
  public
    property Customer: TCustomer read FCustomer write FCustomer;
    function ShipToCountry: string;
  end;

function TOrder.ShipToCountry: string;
begin
  Result := FCustomer.CountryName;
end;
```
