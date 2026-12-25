---
rule: processmessages-in-handler
units: Vcl.Forms, System.Classes
---

# processmessages-in-handler

ProcessMessages runs other events while the handler is still working. A second click starts the same handler again in the middle of the first.

## Wrong

```pascal
type
  TImportForm = class(TForm)
    procedure ImportClick(Sender: TObject);
  end;

procedure TImportForm.ImportClick(Sender: TObject);
begin
  Caption := 'Working';
  Application.ProcessMessages;
end;
```

## Right

```pascal
type
  TImportForm = class(TForm)
    procedure ImportClick(Sender: TObject);
  end;

procedure TImportForm.ImportClick(Sender: TObject);
begin
  Caption := 'Working';
  Update;
end;
```
