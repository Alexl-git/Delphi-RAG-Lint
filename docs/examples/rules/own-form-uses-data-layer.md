---
rule: own-form-uses-data-layer
no-proof: the rule looks at the folder of the used unit, and an example has no folders
no-compile: OrderQueries and OrderService are units of the project
---

# own-form-uses-data-layer

A sample of a rule of your own (a query on the index). A form that talks to the unit `Data\OrderQueries.pas` itself can not be tested without a database, and a change of the tables reaches the screens. Put the folder of your data layer into the query.

## Wrong

```pascal
unit OrderForm;

interface

uses
  Vcl.Forms, OrderQueries;

type
  TOrderForm = class(TForm)
    procedure FormShow(ASender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.FormShow(ASender: TObject);
begin
  Caption := OrderQueries.OpenOrderCount.ToString;
end;

end.
```

## Right

```pascal
unit OrderForm;

interface

uses
  Vcl.Forms, OrderService;

type
  TOrderForm = class(TForm)
    procedure FormShow(ASender: TObject);
  end;

implementation

{$R *.dfm}

procedure TOrderForm.FormShow(ASender: TObject);
begin
  Caption := OrderService.OpenOrderCount.ToString;
end;

end.
```