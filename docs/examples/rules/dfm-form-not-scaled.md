---
rule: dfm-form-not-scaled
scope: project
---

# dfm-form-not-scaled

With large fonts in Windows all windows grow except this one: its texts no longer fit into its labels.

Off by default: 136 findings in 25 sets of real source; 24 were read, all true, but only 14 worth a change.

## Wrong

```pascal Customers.Form.pas
unit Customers.Form;

interface

uses
  Vcl.Forms;

type
  TCustomersForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TCustomersForm.Reload;
begin
  Caption := 'Customers of today';
end;

end.
```

```dfm Customers.Form.dfm
object CustomersForm: TCustomersForm
  Caption = 'Customers'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal Items.Form.pas
unit Items.Form;

interface

uses
  Vcl.Forms;

type
  TItemsForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TItemsForm.Reload;
begin
  Caption := 'Items of today';
end;

end.
```

```dfm Items.Form.dfm
object ItemsForm: TItemsForm
  Caption = 'Items'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal Prices.Form.pas
unit Prices.Form;

interface

uses
  Vcl.Forms;

type
  TPricesForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TPricesForm.Reload;
begin
  Caption := 'Prices of today';
end;

end.
```

```dfm Prices.Form.dfm
object PricesForm: TPricesForm
  Caption = 'Prices'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal Invoices.Form.pas
unit Invoices.Form;

interface

uses
  Vcl.Forms;

type
  TInvoicesForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TInvoicesForm.Reload;
begin
  Caption := 'Invoices of today';
end;

end.
```

```dfm Invoices.Form.dfm
object InvoicesForm: TInvoicesForm
  Caption = 'Invoices'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal Notes.Form.pas
unit Notes.Form;

interface

uses
  Vcl.Forms;

type
  TNotesForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TNotesForm.Reload;
begin
  Caption := 'Notes of today';
end;

end.
```

```dfm Notes.Form.dfm
object NotesForm: TNotesForm
  Caption = 'Notes'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
  Scaled = False
end
```

## Right

```pascal Customers.Form.pas
unit Customers.Form;

interface

uses
  Vcl.Forms;

type
  TCustomersForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TCustomersForm.Reload;
begin
  Caption := 'Customers of today';
end;

end.
```

```dfm Customers.Form.dfm
object CustomersForm: TCustomersForm
  Caption = 'Customers'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal Items.Form.pas
unit Items.Form;

interface

uses
  Vcl.Forms;

type
  TItemsForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TItemsForm.Reload;
begin
  Caption := 'Items of today';
end;

end.
```

```dfm Items.Form.dfm
object ItemsForm: TItemsForm
  Caption = 'Items'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal Prices.Form.pas
unit Prices.Form;

interface

uses
  Vcl.Forms;

type
  TPricesForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TPricesForm.Reload;
begin
  Caption := 'Prices of today';
end;

end.
```

```dfm Prices.Form.dfm
object PricesForm: TPricesForm
  Caption = 'Prices'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal Invoices.Form.pas
unit Invoices.Form;

interface

uses
  Vcl.Forms;

type
  TInvoicesForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TInvoicesForm.Reload;
begin
  Caption := 'Invoices of today';
end;

end.
```

```dfm Invoices.Form.dfm
object InvoicesForm: TInvoicesForm
  Caption = 'Invoices'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```

```pascal Notes.Form.pas
unit Notes.Form;

interface

uses
  Vcl.Forms;

type
  TNotesForm = class(TForm)
    procedure Reload;
  end;

implementation

{$R *.dfm}

procedure TNotesForm.Reload;
begin
  Caption := 'Notes of today';
end;

end.
```

```dfm Notes.Form.dfm
object NotesForm: TNotesForm
  Caption = 'Notes'
  ClientHeight = 120
  ClientWidth = 320
  Position = poScreenCenter
end
```
