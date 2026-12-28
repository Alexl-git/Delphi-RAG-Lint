---
rule: command-does-nothing
units: Vcl.Forms, Vcl.StdCtrls
---

# command-does-nothing

The user clicks Find and nothing happens. He clicks again and then calls for help.

## Wrong

```pascal
type
  TSearchForm = class(TForm)
    FindButton: TButton;
    CloseButton: TButton;
  end;

{$R *.dfm}
```

```dfm
object SearchForm: TSearchForm
  object CloseButton: TButton
    Caption = 'Close'
    ModalResult = 2
  end
  object FindButton: TButton
    Caption = 'Find'
  end
end
```

## Right

```pascal
type
  TSearchForm = class(TForm)
    FindButton: TButton;
    CloseButton: TButton;
    procedure FindButtonClick(Sender: TObject);
  end;

{$R *.dfm}

procedure TSearchForm.FindButtonClick(Sender: TObject);
begin
  Caption := 'searching';
end;
```

```dfm
object SearchForm: TSearchForm
  object CloseButton: TButton
    Caption = 'Close'
    ModalResult = 2
  end
  object FindButton: TButton
    Caption = 'Find'
    OnClick = FindButtonClick
  end
end
```
