---
rule: datamodule-component-unused
scope: project
---

# datamodule-component-unused

The query is created with every start and nobody needs it. The next developer finds two similar ones and cannot know which is the real one. Delete it from the data module.

## Wrong

```pascal
unit OrderData;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient;

type
  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
    OrdersOld: TClientDataSet;
  public
    procedure OpenOrders;
  end;

implementation

{$R *.dfm}

procedure TOrderModule.OpenOrders;
begin
  Orders.Open;
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TClientDataSet
  end
  object OrdersOld: TClientDataSet
  end
end
```

## Right

```pascal
unit OrderData;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient;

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
end;

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TClientDataSet
  end
end
```
