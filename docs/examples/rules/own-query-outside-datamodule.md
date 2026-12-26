---
rule: own-query-outside-datamodule
scope: project
library: yes
---

# own-query-outside-datamodule

A sample of a rule of your own (a query on the index). A query on a form lives as long as the form, and the next form gets a copy of it; a change of the table then has to be made in every copy. Add your own dataset classes to the query.

## Wrong

```pascal
unit OrderEntry;

interface

uses
  System.Classes, Vcl.Forms, FireDAC.Comp.Client;

type
  TOrderForm = class(TForm)
    OrderQuery: TFDQuery;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderForm: TOrderForm
  object OrderQuery: TFDQuery
  end
end
```

## Right

```pascal
unit OrderData;

interface

uses
  System.Classes, FireDAC.Comp.Client;

type
  TOrderData = class(TDataModule)
    OrderQuery: TFDQuery;
  end;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderDataModule: TOrderData
  object OrderQuery: TFDQuery
  end
end
```
