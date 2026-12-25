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

*Generated by `featuregen build --all` from `docs\examples\rules\`; do not edit by hand.*
