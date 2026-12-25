---
rule: dfm-event-handler-missing
scope: project
no-proof: the rule needs the index of the Delphi library, to know what TForm and TComponent declare
---

# dfm-event-handler-missing

The method was renamed in the code, but not in the form file. The program compiles, and the user gets "Error reading SaveButton.OnClick" when he opens the window.

## Wrong

```pascal
unit EditForms;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TEditForm = class(TForm)
    SaveButton: TButton;
    procedure SaveClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TEditForm.SaveClick(Sender: TObject);
begin
  Close;
end;

end.
```

```dfm
object EditForm: TEditForm
  object SaveButton: TButton
    Caption = 'Save'
    OnClick = SaveButtonClick
  end
end
```

## Right

```pascal
unit EditForms;

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls;

type
  TEditForm = class(TForm)
    SaveButton: TButton;
    procedure SaveClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TEditForm.SaveClick(Sender: TObject);
begin
  Close;
end;

end.
```

```dfm
object EditForm: TEditForm
  object SaveButton: TButton
    Caption = 'Save'
    OnClick = SaveClick
  end
end
```
