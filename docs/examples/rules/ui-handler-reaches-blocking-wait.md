---
rule: ui-handler-reaches-blocking-wait
scope: project
library: yes
also: sleep-in-vcl
---

# ui-handler-reaches-blocking-wait

The window does not paint and does not answer until the wait is over. Windows writes "not responding" into its title. A timer waits without holding up the window.

## Wrong

```pascal Shop.Main.pas
unit Shop.Main;

interface

uses
  System.SysUtils, Vcl.Forms, Vcl.StdCtrls;

type
  TMainForm = class(TForm)
    RetryButton: TButton;
    procedure RetryButtonClick(Sender: TObject);
    procedure SendLater;
  strict private
    FSent: Integer;
    procedure Send;
  end;

implementation

{$R *.dfm}

procedure TMainForm.Send;
begin
  FSent := FSent + 1;
  Caption := Format('Sent %d times', [FSent]);
end;

procedure TMainForm.SendLater;
begin
  Sleep(5000);
  Send;
end;

procedure TMainForm.RetryButtonClick(Sender: TObject);
begin
  SendLater;
end;

end.
```

```dfm Shop.Main.dfm
object MainForm: TMainForm
  ClientHeight = 200
  ClientWidth = 300
  object RetryButton: TButton
    OnClick = RetryButtonClick
  end
end
```

## Right

```pascal Shop.Main.pas
unit Shop.Main;

interface

uses
  System.SysUtils, Vcl.ExtCtrls, Vcl.Forms, Vcl.StdCtrls;

type
  TMainForm = class(TForm)
    RetryButton: TButton;
    RetryTimer: TTimer;
    procedure RetryButtonClick(Sender: TObject);
    procedure RetryTimerTimer(Sender: TObject);
  strict private
    FSent: Integer;
    procedure Send;
  end;

implementation

{$R *.dfm}

procedure TMainForm.Send;
begin
  FSent := FSent + 1;
  Caption := Format('Sent %d times', [FSent]);
end;

procedure TMainForm.RetryButtonClick(Sender: TObject);
begin
  RetryTimer.Enabled := True;
end;

procedure TMainForm.RetryTimerTimer(Sender: TObject);
begin
  RetryTimer.Enabled := False;
  Send;
end;

end.
```

```dfm Shop.Main.dfm
object MainForm: TMainForm
  ClientHeight = 200
  ClientWidth = 300
  object RetryButton: TButton
    OnClick = RetryButtonClick
  end
  object RetryTimer: TTimer
    Enabled = False
    Interval = 5000
    OnTimer = RetryTimerTimer
  end
end
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
