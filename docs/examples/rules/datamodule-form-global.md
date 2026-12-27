---
rule: datamodule-form-global
scope: project
also: read-never-assigned
---

# datamodule-form-global

The data module works only while this one form exists. A second window, a report or a test program gets an access violation. The caller hands over what is needed.

## Wrong

```pascal
program Shop;

uses
  Vcl.Forms,
  CustomerForms in 'CustomerForms.pas' {CustomerForm},
  CustomerData in 'CustomerData.pas';

begin
  Application.Initialize;
  Application.CreateForm(TCustomerForm, CustomerForm);
  Application.Run;
end.
```

```pascal
unit CustomerForms;

interface

uses
  Vcl.Forms;

type
  TCustomerForm = class(TForm)
  public
    Filter: string;
  end;

var
  CustomerForm: TCustomerForm;

implementation

{$R *.dfm}

end.
```

```dfm
object CustomerForm: TCustomerForm
end
```

```pascal
unit CustomerData;

interface

uses
  System.Classes;

type
  TCustomerModule = class(TDataModule)
  public
    function Condition: string;
  end;

implementation

uses
  CustomerForms;

function TCustomerModule.Condition: string;
begin
  Result := 'NAME LIKE ' + CustomerForm.Filter;
end;

end.
```

## Right

```pascal
program Shop;

uses
  Vcl.Forms,
  CustomerForms in 'CustomerForms.pas' {CustomerForm},
  CustomerData in 'CustomerData.pas';

begin
  Application.Initialize;
  Application.CreateForm(TCustomerForm, CustomerForm);
  Application.Run;
end.
```

```pascal
unit CustomerForms;

interface

uses
  Vcl.Forms;

type
  TCustomerForm = class(TForm)
  public
    Filter: string;
  end;

var
  CustomerForm: TCustomerForm;

implementation

{$R *.dfm}

end.
```

```dfm
object CustomerForm: TCustomerForm
end
```

```pascal
unit CustomerData;

interface

uses
  System.Classes;

type
  TCustomerModule = class(TDataModule)
  public
    function Condition(const AFilter: string): string;
  end;

implementation

function TCustomerModule.Condition(const AFilter: string): string;
begin
  Result := 'NAME LIKE ' + AFilter;
end;

end.
```
