---
rule: dfm-action-and-onclick
---

# dfm-action-and-onclick

The button has an action, but its click runs another routine. The menu item with the same action saves, the button closes the window, and nobody who reads the action list can explain it.

## Wrong

```pascal
unit MainForms;

interface

uses
  System.Classes, System.Actions, Vcl.Forms, Vcl.StdCtrls, Vcl.ActnList;

type
  TMainForm = class(TForm)
    Actions: TActionList;
    SaveAction: TAction;
    SaveButton: TButton;
    procedure SaveActionExecute(Sender: TObject);
    procedure SaveButtonClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TMainForm.SaveActionExecute(Sender: TObject);
begin
  Caption := 'Saved';
end;

procedure TMainForm.SaveButtonClick(Sender: TObject);
begin
  Close;
end;

end.
```

```dfm
object MainForm: TMainForm
  object SaveButton: TButton
    Action = SaveAction
    OnClick = SaveButtonClick
  end
  object Actions: TActionList
    object SaveAction: TAction
      Caption = 'Save'
      OnExecute = SaveActionExecute
    end
  end
end
```

## Right

```pascal
unit MainForms;

interface

uses
  System.Classes, System.Actions, Vcl.Forms, Vcl.StdCtrls, Vcl.ActnList;

type
  TMainForm = class(TForm)
    Actions: TActionList;
    SaveAction: TAction;
    SaveButton: TButton;
    procedure SaveActionExecute(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TMainForm.SaveActionExecute(Sender: TObject);
begin
  Caption := 'Saved';
end;

end.
```

```dfm
object MainForm: TMainForm
  object SaveButton: TButton
    Action = SaveAction
  end
  object Actions: TActionList
    object SaveAction: TAction
      Caption = 'Save'
      OnExecute = SaveActionExecute
    end
  end
end
```
