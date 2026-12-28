---
rule: typed-text-in-sql-literal
---

# typed-text-in-sql-literal

The user looks for O'Brien. The apostrophe ends the value in the middle of the name, and the statement fails with a syntax error. A text made for it can also change what the statement does.

## Wrong

```pascal Customers.Form.pas
unit Customers.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, FireDAC.Comp.Client;

type
  TCustomersForm = class(TForm)
    NameEdit: TEdit;
    FindButton: TButton;
    CustomerQuery: TFDQuery;
    procedure FindButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TCustomersForm.FindButtonClick(Sender: TObject);
begin
  CustomerQuery.Close;
  CustomerQuery.SQL.Text := 'SELECT ID, CITY FROM CUSTOMER WHERE NAME = ''' + NameEdit.Text + '''';
  CustomerQuery.Open;
end;

end.
```

```dfm Customers.Form.dfm
object CustomersForm: TCustomersForm
  Caption = 'Customers'
  Position = poScreenCenter
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 21
    TabOrder = 0
  end
  object FindButton: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'Find'
    TabOrder = 1
    OnClick = FindButtonClick
  end
  object CustomerQuery: TFDQuery
    Left = 240
    Top = 8
  end
end
```

## Right

```pascal Customers.Form.pas
unit Customers.Form;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, FireDAC.Comp.Client;

type
  TCustomersForm = class(TForm)
    NameEdit: TEdit;
    FindButton: TButton;
    CustomerQuery: TFDQuery;
    procedure FindButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TCustomersForm.FindButtonClick(Sender: TObject);
begin
  CustomerQuery.Close;
  CustomerQuery.SQL.Text := 'SELECT ID, CITY FROM CUSTOMER WHERE NAME = :NAME';
  CustomerQuery.ParamByName('NAME').AsString := NameEdit.Text;
  CustomerQuery.Open;
end;

end.
```

```dfm Customers.Form.dfm
object CustomersForm: TCustomersForm
  Caption = 'Customers'
  Position = poScreenCenter
  object NameEdit: TEdit
    Left = 8
    Top = 8
    Width = 200
    Height = 21
    TabOrder = 0
  end
  object FindButton: TButton
    Left = 8
    Top = 40
    Width = 75
    Height = 25
    Caption = 'Find'
    TabOrder = 1
    OnClick = FindButtonClick
  end
  object CustomerQuery: TFDQuery
    Left = 240
    Top = 8
  end
end
```

## Delphi 5

The same with the BDE: TQuery has ParamByName too. For ADO write ADOQuery1.Parameters.ParamByName('NAME').Value := NameEdit.Text. A Filter has no parameters: Table1.Filter := 'NAME = ' + QuotedStr(NameEdit.Text).