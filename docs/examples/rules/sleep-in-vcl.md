---
rule: sleep-in-vcl
units: System.SysUtils, Vcl.Forms, Vcl.ExtCtrls
---

# sleep-in-vcl

Sleep on the main thread stops the message loop: the window does not paint and Windows marks it as not responding.

## Wrong

```pascal
type
  TStatusForm = class(TForm)
    procedure HideLater(Sender: TObject);
  end;

procedure TStatusForm.HideLater(Sender: TObject);
begin
  Sleep(3000);
  Hide;
end;
```

## Right

```pascal
type
  TStatusForm = class(TForm)
    procedure HideLater(Sender: TObject);
    procedure HideNow(Sender: TObject);
  end;

procedure TStatusForm.HideLater(Sender: TObject);
var
  Timer: TTimer;
begin
  Timer := TTimer.Create(Self);
  Timer.Interval := 3000;
  Timer.OnTimer := HideNow;
end;

procedure TStatusForm.HideNow(Sender: TObject);
begin
  (Sender as TTimer).Enabled := False;
  Hide;
end;
```
