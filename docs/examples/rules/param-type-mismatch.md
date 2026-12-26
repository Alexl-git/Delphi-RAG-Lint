---
rule: param-type-mismatch
scope: project
---

# param-type-mismatch

The column is a date and the parameter gets text. The text is converted with the date format of the server or the driver, so 03/04 becomes another day, or the statement fails. The rule needs a field repository with the columns of the database.

## Wrong

```pascal Orders.Shipping.pas
unit Orders.Shipping;

interface

uses
  FireDAC.Stan.Param, FireDAC.Comp.Client;

procedure SetShipped(AConnection: TFDConnection; AOrderId: Integer; const ADay: string);

implementation

procedure SetShipped(AConnection: TFDConnection; AOrderId: Integer; const ADay: string);
var
  Query: TFDQuery;
begin
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := AConnection;
    Query.SQL.Text := 'UPDATE ORDERS SET SHIPPED = :SHIPPED WHERE ID = :ID';
    Query.ParamByName('SHIPPED').AsString := ADay;
    Query.ParamByName('ID').AsInteger := AOrderId;
    Query.ExecSQL;
  finally
    Query.Free;
  end;
end;

end.
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIPPED, FIELD_KIND=1, FIELD_TYPE=12
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=8
```

## Right

```pascal Orders.Shipping.pas
unit Orders.Shipping;

interface

uses
  FireDAC.Stan.Param, FireDAC.Comp.Client;

procedure SetShipped(AConnection: TFDConnection; AOrderId: Integer; ADay: TDate);

implementation

procedure SetShipped(AConnection: TFDConnection; AOrderId: Integer; ADay: TDate);
var
  Query: TFDQuery;
begin
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := AConnection;
    Query.SQL.Text := 'UPDATE ORDERS SET SHIPPED = :SHIPPED WHERE ID = :ID';
    Query.ParamByName('SHIPPED').AsDate := ADay;
    Query.ParamByName('ID').AsInteger := AOrderId;
    Query.ExecSQL;
  finally
    Query.Free;
  end;
end;

end.
```

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIPPED, FIELD_KIND=1, FIELD_TYPE=12
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=ID, FIELD_KIND=1, FIELD_TYPE=8
```
