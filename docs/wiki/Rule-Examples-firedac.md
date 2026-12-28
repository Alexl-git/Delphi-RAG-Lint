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

## dataset-field-unknown

FieldByName asks for a field that is not among the fields the form file gives the dataset; lint-all only

A dataset with fields from the Fields Editor has these fields and no others, whatever the SELECT returns. FieldByName for another name raises an exception when the line runs, not when you compile. Correct the name, or add the field in the Fields Editor.

Default: OFF, warning.

**Wrong**

```pascal
unit OrderData;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient, System.SysUtils;

type
  TOrderForm = class(TForm)
    Orders: TClientDataSet;
    OrdersPRICE: TFloatField;
    OrdersDAY: TDateTimeField;
    procedure ShowTotal;
  end;

implementation

{$R *.dfm}

procedure TOrderForm.ShowTotal;
var
  Total: Double;
begin
  Total := Orders.FieldByName('AMOUNT').AsFloat;
  Caption := FloatToStr(Total);
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  object Orders: TClientDataSet
    object OrdersPRICE: TFloatField
      FieldName = 'PRICE'
    end
    object OrdersDAY: TDateTimeField
      FieldName = 'DAY'
    end
  end
end
```

**Right**

```pascal
unit OrderData;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient, System.SysUtils;

type
  TOrderForm = class(TForm)
    Orders: TClientDataSet;
    OrdersPRICE: TFloatField;
    OrdersDAY: TDateTimeField;
    procedure ShowTotal;
  end;

implementation

{$R *.dfm}

procedure TOrderForm.ShowTotal;
var
  Total: Double;
begin
  Total := Orders.FieldByName('PRICE').AsFloat;
  Caption := FloatToStr(Total);
end;

end.
```

```dfm
object OrderForm: TOrderForm
  Caption = 'Orders'
  object Orders: TClientDataSet
    object OrdersPRICE: TFloatField
      FieldName = 'PRICE'
    end
    object OrdersDAY: TDateTimeField
      FieldName = 'DAY'
    end
  end
end
```

## dataset-open-without-close

Dataset opened without a matching Close in finally

The query stays open after the work is done, with its cursor on the server and all rows in memory. When First raises, nobody closes it either.

Default: OFF, warning. The code uses `System.Classes, FireDAC.Comp.Client`.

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

Default: OFF, warning. The code uses `Data.DB`.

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

## firedac-open-execsql-mismatch

Open vs ExecSQL does not match the SQL kind

Open expects a result set. An UPDATE returns none, so Open raises at run time although the statement has already been executed.

Default: ON, warning. The code uses `FireDAC.Comp.Client`.

**Wrong**

```pascal
procedure ResetCounters(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'UPDATE counters SET hits = 0 WHERE hits > 0';
  AQuery.Open;
end;
```

**Right**

```pascal
procedure ResetCounters(AQuery: TFDQuery);
begin
  AQuery.SQL.Text := 'UPDATE counters SET hits = 0 WHERE hits > 0';
  AQuery.ExecSQL;
end;
```

## oncalcfields-sets-datafield

The OnCalcFields handler of a dataset assigns a persistent data field (no FieldKind in the .dfm): only calculated fields may be set there

OnCalcFields runs while the dataset is reading. Writing a stored field there raises, or changes data that the user never edited. A field that is only computed for the screen has FieldKind = fkCalculated.

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Form;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient, Vcl.Forms;

type
  TOrderForm = class(TForm)
    Orders: TClientDataSet;
    OrdersPRICE: TCurrencyField;
    OrdersTOTAL: TCurrencyField;
    procedure OrdersCalcFields(DataSet: TDataSet);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OrdersCalcFields(DataSet: TDataSet);
begin
  OrdersTOTAL.Value := OrdersPRICE.Value * 2;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  object Orders: TClientDataSet
    OnCalcFields = OrdersCalcFields
    object OrdersPRICE: TCurrencyField
      FieldName = 'PRICE'
    end
    object OrdersTOTAL: TCurrencyField
      FieldName = 'TOTAL'
    end
  end
end
```

**Right**

```pascal
unit Orders.Form;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient, Vcl.Forms;

type
  TOrderForm = class(TForm)
    Orders: TClientDataSet;
    OrdersPRICE: TCurrencyField;
    OrdersTOTAL: TCurrencyField;
    procedure OrdersCalcFields(DataSet: TDataSet);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.OrdersCalcFields(DataSet: TDataSet);
begin
  OrdersTOTAL.Value := OrdersPRICE.Value * 2;
end;

end.
```

```dfm
object OrderForm: TOrderForm
  object Orders: TClientDataSet
    OnCalcFields = OrdersCalcFields
    object OrdersPRICE: TCurrencyField
      FieldName = 'PRICE'
    end
    object OrdersTOTAL: TCurrencyField
      FieldKind = fkCalculated
      FieldName = 'TOTAL'
    end
  end
end
```

## query-in-loop

Query run once per loop iteration, directly or through a call

One query per item means one round trip to the server per item. With many items the list takes seconds instead of milliseconds.

Default: ON, hint. The code uses `System.Classes, FireDAC.Stan.Param, FireDAC.Comp.Client`.

**Wrong**

```pascal
procedure ShowNames(AQuery: TFDQuery; const AIds: array of Integer);
var
  Id: Integer;
begin
  AQuery.SQL.Text := 'SELECT name FROM customers WHERE id = :id';
  for Id in AIds do
  begin
    AQuery.Close;
    AQuery.Params[0].AsInteger := Id;
    AQuery.Open;
    Writeln(AQuery.Fields[0].AsString);
  end;
end;
```

**Right**

```pascal
procedure ShowNames(AQuery: TFDQuery; ARegion: Integer);
begin
  AQuery.SQL.Text := 'SELECT name FROM customers WHERE region = :region';
  AQuery.Params[0].AsInteger := ARegion;
  AQuery.Open;
  while not AQuery.Eof do
  begin
    Writeln(AQuery.Fields[0].AsString);
    AQuery.Next;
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
