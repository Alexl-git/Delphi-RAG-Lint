---
rule: datamodule-ui-unit-in-uses
scope: project
---

# datamodule-ui-unit-in-uses

The data module opens a message window. On a server nobody sees it and the service waits for ever. Report the error to the caller; he knows whether there is a user.

## Wrong

```pascal
unit OrderData;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient, Vcl.Dialogs;

type
  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
  public
    procedure OpenOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.OpenOrders;
begin
  Orders.Open;
  if Orders.IsEmpty then
    ShowMessage('There are no orders');
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TClientDataSet
  end
end
```

## Right

```pascal
unit OrderData;

interface

uses
  System.Classes, System.SysUtils, Data.DB, Datasnap.DBClient;

type
  EOrderError = class(Exception);

  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
  public
    procedure OpenOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.OpenOrders;
begin
  Orders.Open;
  if Orders.IsEmpty then
    raise EOrderError.Create('There are no orders');
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TClientDataSet
  end
end
```
