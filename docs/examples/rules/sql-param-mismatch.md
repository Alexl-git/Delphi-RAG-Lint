---
rule: sql-param-mismatch
units: System.Classes, FireDAC.Comp.Client, FireDAC.Stan.Param, Data.DB
scope: project
---

# sql-param-mismatch

ParamByName of a name the statement does not have raises an exception at run time, and the parameter that the statement has stays empty.

## Wrong

```pascal
type
  TCustomerData = class(TDataModule)
    CustomerQuery: TFDQuery;
    procedure Load(AId: Integer);
  end;

{$R *.dfm}

procedure TCustomerData.Load(AId: Integer);
begin
  CustomerQuery.ParamByName('CUSTOMER_ID').AsInteger := AId;
  CustomerQuery.Open;
end;
```

```dfm
object CustomerData: TCustomerData
  object CustomerQuery: TFDQuery
    SQL.Strings = (
      'SELECT NAME FROM CUSTOMER WHERE ID = :ID')
  end
end
```

## Right

```pascal
type
  TCustomerData = class(TDataModule)
    CustomerQuery: TFDQuery;
    procedure Load(AId: Integer);
  end;

{$R *.dfm}

procedure TCustomerData.Load(AId: Integer);
begin
  CustomerQuery.ParamByName('ID').AsInteger := AId;
  CustomerQuery.Open;
end;
```

```dfm
object CustomerData: TCustomerData
  object CustomerQuery: TFDQuery
    SQL.Strings = (
      'SELECT NAME FROM CUSTOMER WHERE ID = :ID')
  end
end
```
