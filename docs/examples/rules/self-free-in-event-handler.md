---
rule: self-free-in-event-handler
units: Vcl.Forms, Vcl.StdCtrls
---

# self-free-in-event-handler

The VCL goes on using the form after the handler returns. Release frees it later, when the message has been handled.

## Wrong

```pascal
type
  TInfoForm = class(TForm)
    CloseButton: TButton;
    procedure CloseButtonClick(Sender: TObject);
  end;

{$R *.dfm}

procedure TInfoForm.CloseButtonClick(Sender: TObject);
begin
  Free;
end;
```

```dfm
object InfoForm: TInfoForm
  object CloseButton: TButton
    OnClick = CloseButtonClick
  end
end
```

## Right

```pascal
type
  TInfoForm = class(TForm)
    CloseButton: TButton;
    procedure CloseButtonClick(Sender: TObject);
  end;

{$R *.dfm}

procedure TInfoForm.CloseButtonClick(Sender: TObject);
begin
  Release;
end;
```

```dfm
object InfoForm: TInfoForm
  object CloseButton: TButton
    OnClick = CloseButtonClick
  end
end
```
