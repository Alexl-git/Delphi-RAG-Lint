---
rule: dataset-shared-by-unrelated-forms
scope: project
---

# dataset-shared-by-unrelated-forms

All windows look at one cursor. When the user scrolls in one of them, the record changes in the others too, and a filter set here empties the grid there. Every window gets a dataset of its own.

## Wrong

```pascal
unit OrderData;

interface

uses
  System.Classes, Datasnap.DBClient;

type
  TOrderModule = class(TDataModule)
    Orders: TClientDataSet;
  end;

var
  OrderModule: TOrderModule;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderModule: TOrderModule
  object Orders: TClientDataSet
  end
end
```

```pascal
unit ListForms;

interface

uses
  Vcl.Forms, Data.DB;

type
  TListForm = class(TForm)
    OrderSource: TDataSource;
  end;

implementation

{$R *.dfm}

uses
  OrderData;

end.
```

```dfm
object ListForm: TListForm
  object OrderSource: TDataSource
    DataSet = OrderModule.Orders
  end
end
```

```pascal
unit PrintForms;

interface

uses
  Vcl.Forms, Data.DB;

type
  TPrintForm = class(TForm)
    OrderSource: TDataSource;
  end;

implementation

{$R *.dfm}

uses
  OrderData;

end.
```

```dfm
object PrintForm: TPrintForm
  object OrderSource: TDataSource
    DataSet = OrderModule.Orders
  end
end
```

```pascal
unit SearchForms;

interface

uses
  Vcl.Forms, Data.DB;

type
  TSearchForm = class(TForm)
    OrderSource: TDataSource;
  end;

implementation

{$R *.dfm}

uses
  OrderData;

end.
```

```dfm
object SearchForm: TSearchForm
  object OrderSource: TDataSource
    DataSet = OrderModule.Orders
  end
end
```

## Right

```pascal
unit ListForms;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient;

type
  TListForm = class(TForm)
    ListOrders: TClientDataSet;
    OrderSource: TDataSource;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object ListForm: TListForm
  object ListOrders: TClientDataSet
  end
  object OrderSource: TDataSource
    DataSet = ListOrders
  end
end
```

```pascal
unit PrintForms;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient;

type
  TPrintForm = class(TForm)
    PrintOrders: TClientDataSet;
    OrderSource: TDataSource;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object PrintForm: TPrintForm
  object PrintOrders: TClientDataSet
  end
  object OrderSource: TDataSource
    DataSet = PrintOrders
  end
end
```

```pascal
unit SearchForms;

interface

uses
  Vcl.Forms, Data.DB, Datasnap.DBClient;

type
  TSearchForm = class(TForm)
    SearchOrders: TClientDataSet;
    OrderSource: TDataSource;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object SearchForm: TSearchForm
  object SearchOrders: TClientDataSet
  end
  object OrderSource: TDataSource
    DataSet = SearchOrders
  end
end
```
