---
rule: repo-enum-drift
scope: project
---

# repo-enum-drift

The table stores the number of the value. The new value went into the middle, so every order that was closed is now shown as late.

## Wrong

```pascal Orders.Data.pas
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

```dfm Orders.Data.dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersSTATE: TIntegerField
      FieldName = 'STATE'
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, ISENUM=1, ENUMTYPE=TOrderState
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=1, NAME=osNew, ESTRING=New, EVALUE=0
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=2, NAME=osClosed, ESTRING=Closed, EVALUE=1
```

## Right

```pascal Orders.Data.pas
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

```dfm Orders.Data.dfm
object OrderModule: TOrderModule
  object Orders: TFDQuery
    UpdateOptions.UpdateTableName = 'ORDERS'
    object OrdersSTATE: TIntegerField
      FieldName = 'STATE'
    end
  end
end
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=STATE, FIELD_KIND=1, ISENUM=1, ENUMTYPE=TOrderState
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=1, NAME=osNew, ESTRING=New, EVALUE=0
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=2, NAME=osClosed, ESTRING=Closed, EVALUE=1
DL_ENUMVALUES: ENUMTYPE=TOrderState, EORDER=3, NAME=osLate, ESTRING=Late, EVALUE=2
```
