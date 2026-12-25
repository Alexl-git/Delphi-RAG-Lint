---
rule: unconnected-control
units: Vcl.Forms, Vcl.StdCtrls
---

# unconnected-control

A button without a handler or action does nothing when the user clicks it.

## Wrong

```pascal
type
  TSearchForm = class(TForm)
    FindButton: TButton;
  end;

{$R *.dfm}
```

```dfm
object SearchForm: TSearchForm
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
  object FindButton: TButton
    Caption = 'Find'
    OnClick = FindButtonClick
  end
end
```
