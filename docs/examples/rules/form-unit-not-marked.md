---
rule: form-unit-not-marked
scope: project
---

# form-unit-not-marked

The project lists the unit of a form as a plain unit. The program still compiles and runs, but the project no longer says that the unit has a form.

## Wrong

```pascal
program Demo;

uses
  Vcl.Forms,
  Orders in 'Orders.pas';

begin
  Application.CreateForm(TOrderForm, OrderForm);
  Application.Run;
end.
```

```pascal
unit Orders;

interface

uses
  Vcl.Forms;

type
  TOrderForm = class(TForm)
  end;

var
  OrderForm: TOrderForm;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderForm: TOrderForm
end
```

## Right

```pascal
program Demo;

uses
  Vcl.Forms,
  Orders in 'Orders.pas' {OrderForm};

begin
  Application.CreateForm(TOrderForm, OrderForm);
  Application.Run;
end.
```

```pascal
unit Orders;

interface

uses
  Vcl.Forms;

type
  TOrderForm = class(TForm)
  end;

var
  OrderForm: TOrderForm;

implementation

{$R *.dfm}

end.
```

```dfm
object OrderForm: TOrderForm
end
```

## Delphi 5

Delphi 5 has no .dproj: only the comment in the .dpr counts. Write the units without their scope: Forms.
