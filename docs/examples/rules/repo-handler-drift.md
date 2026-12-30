---
rule: repo-handler-drift
scope: project
---

# repo-handler-drift

The repository stores one code for the field, and this form has another one. The same column looks different on two forms.

## Wrong

```pascal Orders.Data.pas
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

```dfm Orders.Data.dfm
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

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIP_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60, ONGETTEXT_BODY=Text := Sender.AsString.ToUpper;
```

## Right

```pascal Orders.Data.pas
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

```dfm Orders.Data.dfm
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

```text Repository.txt
DL_FIELDS_INFO: TABLE_NAME=ORDERS, FIELD_NAME=SHIP_NAME, FIELD_KIND=1, FIELD_TYPE=37, CHAR_LENGTH=60, ONGETTEXT_BODY=Text := Sender.AsString.ToUpper;
```
