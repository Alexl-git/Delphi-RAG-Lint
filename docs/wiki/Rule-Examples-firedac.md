# Rule examples: firedac

All groups: [Rule examples](Rule-Examples).

## calc-field-read-before-calculated

The OnCalcFields handler of a dataset reads a calculated field (FieldKind = fkCalculated in the .dfm) before it assigns it: the dataset cleared it, so the read sees Null

The dataset empties all calculated fields before each call. The tax is calculated from a total that is not there yet, so it is always 0.

Default: OFF, warning.

**Wrong**

```pascal
unit OrderData;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient;

type
  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
    OrdersPrice: TIntegerField;
    OrdersTotal: TIntegerField;
    OrdersTax: TIntegerField;
    procedure OrdersCalcFields(ADataSet: TDataSet);
  end;

implementation

{$R *.dfm}

procedure TOrderModule.OrdersCalcFields(ADataSet: TDataSet);
begin
  OrdersTax.AsInteger := OrdersTotal.AsInteger div 5;
  OrdersTotal.AsInteger := OrdersPrice.AsInteger * 2;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TClientDataSet
    OnCalcFields = OrdersCalcFields
    object OrdersPrice: TIntegerField
      FieldName = 'PRICE'
    end
    object OrdersTotal: TIntegerField
      FieldKind = fkCalculated
      FieldName = 'TOTAL'
      Calculated = True
    end
    object OrdersTax: TIntegerField
      FieldKind = fkCalculated
      FieldName = 'TAX'
      Calculated = True
    end
  end
end
```

**Right**

```pascal
unit OrderData;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient;

type
  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
    OrdersPrice: TIntegerField;
    OrdersTotal: TIntegerField;
    OrdersTax: TIntegerField;
    procedure OrdersCalcFields(ADataSet: TDataSet);
  end;

implementation

{$R *.dfm}

procedure TOrderModule.OrdersCalcFields(ADataSet: TDataSet);
begin
  OrdersTotal.AsInteger := OrdersPrice.AsInteger * 2;
  OrdersTax.AsInteger := OrdersTotal.AsInteger div 5;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TClientDataSet
    OnCalcFields = OrdersCalcFields
    object OrdersPrice: TIntegerField
      FieldName = 'PRICE'
    end
    object OrdersTotal: TIntegerField
      FieldKind = fkCalculated
      FieldName = 'TOTAL'
      Calculated = True
    end
    object OrdersTax: TIntegerField
      FieldKind = fkCalculated
      FieldName = 'TAX'
      Calculated = True
    end
  end
end
```

## dataset-open-without-close

Dataset opened without a matching Close in finally

The query stays open after the work is done, with its cursor on the server and all rows in memory. When First raises, nobody closes it either.

Default: ON, warning. The code uses `System.Classes, FireDAC.Comp.Client`.

**Wrong**

```pascal
function FirstName(AModule: TComponent): string;
var
  Query: TFDQuery;
begin
  Query := AModule.FindComponent('NameQuery') as TFDQuery;
  Query.Open;
  Query.First;
  Result := Query.Fields[0].AsString;
end;
```

**Right**

```pascal
function FirstName(AModule: TComponent): string;
var
  Query: TFDQuery;
begin
  Query := AModule.FindComponent('NameQuery') as TFDQuery;
  Query.Open;
  try
    Query.First;
    Result := Query.Fields[0].AsString;
  finally
    Query.Close;
  end;
end;
```

## field-by-name-in-loop

FieldByName called inside a loop -- cache the field

FieldByName compares the name with all columns, again for every row. With a wide table that takes longer than reading the data.

Default: ON, warning. The code uses `Data.DB`.

**Wrong**

```pascal
function SumOfAmounts(AOrders: TDataSet): Integer;
begin
  Result := 0;
  while not AOrders.Eof do
  begin
    Result := Result + AOrders.FieldByName('AMOUNT').AsInteger;
    AOrders.Next;
  end;
end;
```

**Right**

```pascal
function SumOfAmounts(AOrders: TDataSet): Integer;
var
  Amount: TField;
begin
  Result := 0;
  Amount := AOrders.FieldByName('AMOUNT');
  while not AOrders.Eof do
  begin
    Result := Result + Amount.AsInteger;
    AOrders.Next;
  end;
end;
```

## sql-param-mismatch

ParamByName of a parameter the SQL does not have, or a SQL parameter that is never set

ParamByName of a name the statement does not have raises an exception at run time, and the parameter that the statement has stays empty.

Default: ON, warning. The code uses `System.Classes, FireDAC.Comp.Client, FireDAC.Stan.Param, Data.DB`.

**Wrong**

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

**Right**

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

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
