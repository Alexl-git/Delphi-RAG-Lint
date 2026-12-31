# Rule examples: field repo

All groups: [Rule examples](Rule-Examples).

## repo-constraint-without-message

UNIQUE, CHECK or foreign-key constraint without a DL\_ERROR\_MESSAGES row (the user sees the raw database error)

When somebody saves a second order with the same code, the user reads the raw text of the database. With a message in the repository he reads what is wrong.

Default: OFF, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCODE: TStringField
      FieldName = 'CODE'
      Size = 10
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, CHAR_LENGTH=10
DL_CONSTRAINTS: CONSTRAINT_NAME=UQ_ORDERS_CODE, TABLE_NAME=ORDERS, KIND=UNIQUE
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCODE: TStringField
      FieldName = 'CODE'
      Size = 10
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, CHAR_LENGTH=10
DL_CONSTRAINTS: CONSTRAINT_NAME=UQ_ORDERS_CODE, TABLE_NAME=ORDERS, KIND=UNIQUE
DL_ERROR_MESSAGES: CONSTRAINT_NAME=UQ_ORDERS_CODE, CONSTR_TYPE=UNIQUE, MESSAGE_STRING=This order code exists already
```

## repo-derived-field-editable

Grid column bound to a calculated, lookup or aggregate repository field (FIELD\_KIND 2-5) that the user can edit

The total is calculated. The user can type into the column, and what he typed is gone with the next refresh.

Default: ON, warning.

**Wrong**

```dfm
object OrderForm: TOrderForm
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
  end
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object Grid: TcxGrid
    object View: TcxGridDBTableView
      DataController.DataSource = OrderSource
      object ViewTOTAL: TcxGridDBColumn
        DataBinding.FieldName = 'TOTAL'
      end
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=TOTAL, FIELD_KIND=2
```

**Right**

```dfm
object OrderForm: TOrderForm
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
  end
  object OrderSource: TDataSource
    DataSet = Orders
  end
  object Grid: TcxGrid
    object View: TcxGridDBTableView
      DataController.DataSource = OrderSource
      object ViewTOTAL: TcxGridDBColumn
        DataBinding.FieldName = 'TOTAL'
        Options.Editing = False
      end
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=TOTAL, FIELD_KIND=2
```

## repo-displayformat-drift

DisplayFormat / EditFormat of a field or grid column differs from the field repository

The repository says how an amount looks. This form shows one decimal place less, and the sum on the screen does not agree with the one on paper.

Default: OFF, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersTOTAL: TFloatField
      FieldName = 'TOTAL'
      DisplayFormat = '0.0'
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=TOTAL, FIELD_KIND=1, DISPLAY_FORMAT=0.00
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersTOTAL: TFloatField
      FieldName = 'TOTAL'
      DisplayFormat = '0.00'
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=TOTAL, FIELD_KIND=1, DISPLAY_FORMAT=0.00
```

## repo-enum-drift

Delphi enum of an ISENUM repository field has other members than its DL\_ENUMVALUES rows

The table stores the number of the value. The new value went into the middle, so every order that was closed is now shown as late.

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderState = (osNew = 0, osLate = 1, osClosed = 2);

  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
    OrdersSTATE: TIntegerField;
  public
    function StateText: string;
  end;

implementation

{$R *.dfm}

function TOrderModule.StateText: string;
begin
  if Orders.IsEmpty then
    Exit('');
  case TOrderState(OrdersSTATE.AsInteger) of
    osNew: Result := 'new';
    osLate: Result := 'late';
    osClosed: Result := 'closed';
  else
    Result := '';
  end;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersSTATE: TIntegerField
      FieldName = 'STATE'
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, ISENUM=1, ENUMTYPE=TOrderState
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=1, NAME=osNew, ESTRING=New, EVALUE=0
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=2, NAME=osClosed, ESTRING=Closed, EVALUE=1
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderState = (osNew = 0, osClosed = 1, osLate = 2);

  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
    OrdersSTATE: TIntegerField;
  public
    function StateText: string;
  end;

implementation

{$R *.dfm}

function TOrderModule.StateText: string;
begin
  if Orders.IsEmpty then
    Exit('');
  case TOrderState(OrdersSTATE.AsInteger) of
    osNew: Result := 'new';
    osLate: Result := 'late';
    osClosed: Result := 'closed';
  else
    Result := '';
  end;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersSTATE: TIntegerField
      FieldName = 'STATE'
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, ISENUM=1, ENUMTYPE=TOrderState
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=1, NAME=osNew, ESTRING=New, EVALUE=0
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=2, NAME=osClosed, ESTRING=Closed, EVALUE=1
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=3, NAME=osLate, ESTRING=Late, EVALUE=2
```

## repo-field-unused

Field repository field that no control, grid column, lookup, persistent field or code of the project uses

The repository describes a field that no form, no lookup and no code uses. Take it out, or find the form that lost it.

Default: OFF, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCODE: TStringField
      FieldName = 'CODE'
      Size = 10
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, CHAR_LENGTH=10
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=OLD_CODE, FIELD_KIND=1, CHAR_LENGTH=10
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCODE: TStringField
      FieldName = 'CODE'
      Size = 10
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CODE, FIELD_KIND=1, CHAR_LENGTH=10
```

## repo-generator-drift

UpdateOptions.GeneratorName of a dataset differs from the generator the field repository records

Two generators give out keys for one table. Sooner or later both give the same number, and the insert fails.

Default: OFF, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    UpdateOptions.GeneratorName = 'GEN_ORDER'
    object OrdersID: TIntegerField
      FieldName = 'ID'
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, PRIMARY_KEY=1
DL_DATASETS_INFO: DS_ID=1, UPDATE_TABLE_NAME=ORDERS, KEY_FIELD=ID, NAME_GENERATOR=GEN_ORDERS_ID
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    UpdateOptions.GeneratorName = 'GEN_ORDERS_ID'
    object OrdersID: TIntegerField
      FieldName = 'ID'
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, PRIMARY_KEY=1
DL_DATASETS_INFO: DS_ID=1, UPDATE_TABLE_NAME=ORDERS, KEY_FIELD=ID, NAME_GENERATOR=GEN_ORDERS_ID
```

## repo-handler-drift

The handler of a field event in a form is not the code the field repository stores for it

The repository stores one code for the field, and this form has another one. The same column looks different on two forms.

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.SysUtils, System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
    OrdersSHIP_NAME: TStringField;
    procedure OrdersSHIP_NAMEGetText(Sender: TField; var Text: string; DisplayText: Boolean);
  public
    procedure ShowOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.ShowOrders;
begin
  Orders.Open;
end;

procedure TOrderModule.OrdersSHIP_NAMEGetText(Sender: TField; var Text: string; DisplayText: Boolean);
begin
  Text := Trim(Sender.AsString);
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    SQL.Strings = (
      'select SHIP_NAME from ORDERS')
    object OrdersSHIP_NAME: TStringField
      FieldName = 'SHIP_NAME'
      OnGetText = OrdersSHIP_NAMEGetText
      Size = 60
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIP_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60, ONGETTEXT_BODY=Text := Sender.AsString.ToUpper;
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.SysUtils, System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
    OrdersSHIP_NAME: TStringField;
    procedure OrdersSHIP_NAMEGetText(Sender: TField; var Text: string; DisplayText: Boolean);
  public
    procedure ShowOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.ShowOrders;
begin
  Orders.Open;
end;

procedure TOrderModule.OrdersSHIP_NAMEGetText(Sender: TField; var Text: string; DisplayText: Boolean);
begin
  Text := Sender.AsString.ToUpper;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    SQL.Strings = (
      'select SHIP_NAME from ORDERS')
    object OrdersSHIP_NAME: TStringField
      FieldName = 'SHIP_NAME'
      OnGetText = OrdersSHIP_NAMEGetText
      Size = 60
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIP_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60, ONGETTEXT_BODY=Text := Sender.AsString.ToUpper;
```

## repo-handler-orphan

Field repository handler body without its DFM event binding, or a DFM handler on a field whose repository body is empty

The repository has the text of an event handler for this field, but the form does not call it. The field shows its raw value, and nobody sees why.

Default: OFF, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersSTATE: TStringField
      FieldName = 'STATE'
      Size = 10
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, CHAR_LENGTH=10, ONGETTEXT_BODY=ShowState;
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersSTATE: TStringField
      FieldName = 'STATE'
      Size = 10
      OnGetText = OrdersSTATEGetText
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, CHAR_LENGTH=10, ONGETTEXT_BODY=ShowState;
```

## repo-key-field-drift

UpdateOptions.KeyFields of a dataset differs from DL\_DATASETS\_INFO.KEY\_FIELD

The query finds the row to update by this field. With a field that is not the key, one edit changes several rows.

Default: OFF, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    UpdateOptions.KeyFields = 'CUSTOMER_ID'
    object OrdersCUSTOMER_ID: TIntegerField
      FieldName = 'CUSTOMER_ID'
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, PRIMARY_KEY=1
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER_ID, FIELD_KIND=1
DL_DATASETS_INFO: DS_ID=1, UPDATE_TABLE_NAME=ORDERS, KEY_FIELD=ID
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    UpdateOptions.KeyFields = 'ID'
    object OrdersID: TIntegerField
      FieldName = 'ID'
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, PRIMARY_KEY=1
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER_ID, FIELD_KIND=1
DL_DATASETS_INFO: DS_ID=1, UPDATE_TABLE_NAME=ORDERS, KEY_FIELD=ID
```

## repo-lookup-dataset-missing

Field repository lookup row whose LOOKUP\_DATASET names a component that no form of the project declares

The repository takes the names from a query that no form has any more. The generated lookup stays empty.

Default: OFF, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Customers: TFDQuery
    UpdateOptions.UpdateTableName = 'CUSTOMER'
  end
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCUSTOMER: TStringField
      FieldKind = fkLookup
      FieldName = 'CUSTOMER'
      LookupDataSet = Customers
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'CUSTOMER_ID'
      Size = 40
      Lookup = True
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER, FIELD_KIND=3, ISLOOKUP=1, DESTTABLE=CUSTOMER, SOURCEKEY=CUSTOMER_ID, DESTKEY=ID, DESTVALUE=NAME, LOOKUP_DATASET=Clients
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Customers: TFDQuery
    UpdateOptions.UpdateTableName = 'CUSTOMER'
  end
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCUSTOMER: TStringField
      FieldKind = fkLookup
      FieldName = 'CUSTOMER'
      LookupDataSet = Customers
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'CUSTOMER_ID'
      Size = 40
      Lookup = True
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER, FIELD_KIND=3, ISLOOKUP=1, DESTTABLE=CUSTOMER, SOURCEKEY=CUSTOMER_ID, DESTKEY=ID, DESTVALUE=NAME, LOOKUP_DATASET=Customers
```

## repo-lookup-keyfields-drift

Lookup field whose KeyFields / LookupKeyFields / LookupResultField differs from the field repository (SOURCEKEY / DESTKEY / DESTVALUE)

The lookup starts from the wrong column. The form shows a customer name, but the name of another customer.

Default: OFF, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Customers: TFDQuery
    UpdateOptions.UpdateTableName = 'CUSTOMER'
  end
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCUSTOMER: TStringField
      FieldKind = fkLookup
      FieldName = 'CUSTOMER'
      LookupDataSet = Customers
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'AGENT_ID'
      Size = 40
      Lookup = True
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER, FIELD_KIND=3, ISLOOKUP=1, DESTTABLE=CUSTOMER, SOURCEKEY=CUSTOMER_ID, DESTKEY=ID, DESTVALUE=NAME, LOOKUP_DATASET=Customers
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Customers: TFDQuery
    UpdateOptions.UpdateTableName = 'CUSTOMER'
  end
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersCUSTOMER: TStringField
      FieldKind = fkLookup
      FieldName = 'CUSTOMER'
      LookupDataSet = Customers
      LookupKeyFields = 'ID'
      LookupResultField = 'NAME'
      KeyFields = 'CUSTOMER_ID'
      Size = 40
      Lookup = True
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER, FIELD_KIND=3, ISLOOKUP=1, DESTTABLE=CUSTOMER, SOURCEKEY=CUSTOMER_ID, DESTKEY=ID, DESTVALUE=NAME, LOOKUP_DATASET=Customers
```

## repo-orm-unit-drift

A generated ORM unit does not have the properties the field repository generates today

The table got a column, and the generated unit was not written again. The program loads and saves the row without that value, and nothing says so.

Default: OFF, warning.

**Wrong**

```pascal
unit iORDERS;

interface

type
  ImcORDERS = interface
    ['{5C7A0E6B-5E0B-4B1A-9C55-0A6A2B1D7F10}']
    {$REGION 'DB-RAD 1'}
    function GetID: Int64;
    procedure SetID(const pValue: Int64);
    {$ENDREGION 'DB-RAD 1'}
    {$REGION 'DB-RAD 2'}
    property ID : Int64 read GetID write SetID;
    {$ENDREGION 'DB-RAD 2'}
  end;

implementation

end.
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16, VAR_TYPE=Int64, FIELD_AS_TYPE=AsLargeInt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIP_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60, VAR_TYPE=string, FIELD_AS_TYPE=AsString
```

**Right**

```pascal
unit iORDERS;

interface

type
  ImcORDERS = interface
    ['{5C7A0E6B-5E0B-4B1A-9C55-0A6A2B1D7F10}']
    {$REGION 'DB-RAD 1'}
    function GetID: Int64;
    procedure SetID(const pValue: Int64);
    function GetSHIP_NAME: string;
    procedure SetSHIP_NAME(const pValue: string);
    {$ENDREGION 'DB-RAD 1'}
    {$REGION 'DB-RAD 2'}
    property ID : Int64 read GetID write SetID;
    property SHIP_NAME : string read GetSHIP_NAME write SetSHIP_NAME;
    {$ENDREGION 'DB-RAD 2'}
  end;

implementation

end.
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16, VAR_TYPE=Int64, FIELD_AS_TYPE=AsLargeInt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIP_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60, VAR_TYPE=string, FIELD_AS_TYPE=AsString
```

## repo-visible-drift

Visible of a field or grid column disagrees with the VISIBLE flag of the field repository

The repository hides this field from the user. The form shows it, or the other way round.

Default: ON, warning.

**Wrong**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersMARGIN: TFloatField
      FieldName = 'MARGIN'
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=MARGIN, FIELD_KIND=1, VISIBLE=0
```

**Right**

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersMARGIN: TFloatField
      FieldName = 'MARGIN'
      Visible = False
    end
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=MARGIN, FIELD_KIND=1, VISIBLE=0
```

## schema-computed-column-written

An INSERT, an UPDATE or a field assignment that sets a COMPUTED BY column (field repository)

The database computes the column from others and accepts no value for it. The statement fails with "attempted update of read-only column".

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure DoubleOrder;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.DoubleOrder;
begin
  Orders.Edit;
  Orders.FieldByName('TOTAL').AsFloat := Orders.FieldByName('QTY').AsInteger * 2;
  Orders.Post;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=QTY, FIELD_KIND=1, FIELD_TYPE=8
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=TOTAL, FIELD_KIND=1, FIELD_TYPE=27, COMPUTED_SOURCE=(QTY * PRICE)
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure DoubleOrder;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.DoubleOrder;
begin
  Orders.Edit;
  Orders.FieldByName('QTY').AsInteger := Orders.FieldByName('QTY').AsInteger * 2;
  Orders.Post;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=QTY, FIELD_KIND=1, FIELD_TYPE=8
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=TOTAL, FIELD_KIND=1, FIELD_TYPE=27, COMPUTED_SOURCE=(QTY * PRICE)
```

## schema-join-not-on-key

SQL joins two tables on other columns than their foreign key, or on a part of it (field repository)

The tables are linked by a foreign key, and the query compares two other columns. Two customers with one name each get the orders of the other.

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure ShowOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.ShowOrders;
begin
  Orders.SQL.Text := 'select O.ID, C.NAME from ORDERS O join CUSTOMERS C on C.NAME = O.SHIP_NAME';
  Orders.Open;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER_ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIP_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60
DL_FIELDS_INFO: TABLE_NAME=CUSTOMERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=CUSTOMERS, FIELD_NAME=NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60
DL_CONSTRAINTS: CONSTRAINT_NAME=PK_CUSTOMERS, TABLE_NAME=CUSTOMERS, KIND=PK
DL_CONSTRAINT_COLUMNS: CONSTRAINT_NAME=PK_CUSTOMERS, POSITION=0, COLUMN_NAME=ID
DL_CONSTRAINTS: CONSTRAINT_NAME=FK_ORDERS_CUSTOMERS, TABLE_NAME=ORDERS, KIND=FK, REF_TABLE=CUSTOMERS, REF_CONSTRAINT=PK_CUSTOMERS
DL_CONSTRAINT_COLUMNS: CONSTRAINT_NAME=FK_ORDERS_CUSTOMERS, POSITION=0, COLUMN_NAME=CUSTOMER_ID
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure ShowOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.ShowOrders;
begin
  Orders.SQL.Text := 'select O.ID, C.NAME from ORDERS O join CUSTOMERS C on C.ID = O.CUSTOMER_ID';
  Orders.Open;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER_ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIP_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60
DL_FIELDS_INFO: TABLE_NAME=CUSTOMERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=CUSTOMERS, FIELD_NAME=NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60
DL_CONSTRAINTS: CONSTRAINT_NAME=PK_CUSTOMERS, TABLE_NAME=CUSTOMERS, KIND=PK
DL_CONSTRAINT_COLUMNS: CONSTRAINT_NAME=PK_CUSTOMERS, POSITION=0, COLUMN_NAME=ID
DL_CONSTRAINTS: CONSTRAINT_NAME=FK_ORDERS_CUSTOMERS, TABLE_NAME=ORDERS, KIND=FK, REF_TABLE=CUSTOMERS, REF_CONSTRAINT=PK_CUSTOMERS
DL_CONSTRAINT_COLUMNS: CONSTRAINT_NAME=FK_ORDERS_CUSTOMERS, POSITION=0, COLUMN_NAME=CUSTOMER_ID
```

## schema-required-set-null

Clear, Null or a NULL in SQL that reaches a NOT NULL column which the database does not fill (field repository)

The column is NOT NULL, and no default, trigger or generator fills it. Post fails with a validation error for the column.

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure ReleaseOrder;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.ReleaseOrder;
begin
  Orders.Edit;
  Orders.FieldByName('CUSTOMER').Clear;
  Orders.Post;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=20, NULL_FLAG=1
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure ReleaseOrder;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.ReleaseOrder;
begin
  Orders.Edit;
  Orders.FieldByName('CUSTOMER').AsString := 'NOBODY';
  Orders.Post;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=20, NULL_FLAG=1
```

## schema-search-without-index

SQL searches a table by a column that no index of it starts with (field repository)

No index of the table starts with the column, so the database reads every row to find a few. With a small test database nobody notices.

Default: OFF, hint.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure ShowOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.ShowOrders;
begin
  Orders.SQL.Text := 'select ID from ORDERS where SHIP_NAME = :NAME';
  Orders.Open;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER_ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIP_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60
DL_TABLES_INFO: TABLE_NAME=ORDERS, RELATION_KIND=PERSISTENT
DL_INDICES: INDEX_NAME=IX_ORDERS_CUSTOMER, TABLE_NAME=ORDERS
DL_INDEX_SEGMENTS: INDEX_NAME=IX_ORDERS_CUSTOMER, POSITION=0, COLUMN_NAME=CUSTOMER_ID
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure ShowOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.ShowOrders;
begin
  Orders.SQL.Text := 'select ID from ORDERS where CUSTOMER_ID = :CUSTOMER and SHIP_NAME = :NAME';
  Orders.Open;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=CUSTOMER_ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIP_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60
DL_TABLES_INFO: TABLE_NAME=ORDERS, RELATION_KIND=PERSISTENT
DL_INDICES: INDEX_NAME=IX_ORDERS_CUSTOMER, TABLE_NAME=ORDERS
DL_INDEX_SEGMENTS: INDEX_NAME=IX_ORDERS_CUSTOMER, POSITION=0, COLUMN_NAME=CUSTOMER_ID
```

## schema-sensitive-field-exposed

The value of a field marked as sensitive goes into a log, a text file, a list or JSON (field repository)

The field is marked as sensitive in the field repository. A log is copied, mailed and kept longer than the data itself, so the value ends where nobody protects it.

Default: OFF, warning.

**Wrong**

```pascal
unit Patients.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TPatientModule = class(TDataModule)
    Patients: TFDQuery;
  public
    procedure LogPatient;
  end;

implementation

uses
  System.SysUtils, Winapi.Windows;

{$R *.dfm}

procedure TPatientModule.LogPatient;
begin
  OutputDebugString(PChar('patient ' + Patients.FieldByName('FULL_NAME').AsString));
end;

end.
```

```dfm
object PatientModule: TPatientModule
  object Patients: TFDQuery
    SQL.Strings = (
      'select ID, FULL_NAME from PATIENT')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=PATIENT, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=PATIENT, FIELD_NAME=FULL_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60, SENSITIVE=personal
```

**Right**

```pascal
unit Patients.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TPatientModule = class(TDataModule)
    Patients: TFDQuery;
  public
    procedure LogPatient;
  end;

implementation

uses
  System.SysUtils, Winapi.Windows;

{$R *.dfm}

procedure TPatientModule.LogPatient;
begin
  OutputDebugString(PChar('patient ' + Patients.FieldByName('ID').AsString));
end;

end.
```

```dfm
object PatientModule: TPatientModule
  object Patients: TFDQuery
    SQL.Strings = (
      'select ID, FULL_NAME from PATIENT')
  end
end
```

```text
DL_FIELDS_INFO: TABLE_NAME=PATIENT, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=16
DL_FIELDS_INFO: TABLE_NAME=PATIENT, FIELD_NAME=FULL_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60, SENSITIVE=personal
```

## schema-value-not-in-check

A literal or a combo box item that the CHECK or the value list of its column does not allow (field repository)

The CHECK of the column allows other values. The compiler cannot know that; the database refuses the row, and only when a user saves it.

Default: OFF, warning.

**Wrong**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure CloseOrder;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.CloseOrder;
begin
  Orders.Edit;
  Orders.FieldByName('STATE').AsString := 'Closed';
  Orders.Post;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_DOMAINS: DOMAIN_NAME=D_STATE, FIELD_TYPE=37, CHAR_LENGTH=6, CHECK_SOURCE=CHECK (VALUE = 'O' OR VALUE = 'C')
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=6, DOMAIN_NAME=D_STATE
```

**Right**

```pascal
unit Orders.Data;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TOrderModule = class(TDataModule)
    Orders: TFDQuery;
  public
    procedure CloseOrder;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.CloseOrder;
begin
  Orders.Edit;
  Orders.FieldByName('STATE').AsString := 'C';
  Orders.Post;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    SQL.Strings = (
      'select * from ORDERS')
  end
end
```

```text
DL_DOMAINS: DOMAIN_NAME=D_STATE, FIELD_TYPE=37, CHAR_LENGTH=6, CHECK_SOURCE=CHECK (VALUE = 'O' OR VALUE = 'C')
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=6, DOMAIN_NAME=D_STATE
```

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
