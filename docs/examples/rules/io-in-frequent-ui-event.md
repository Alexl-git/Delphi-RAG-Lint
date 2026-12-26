---
rule: io-in-frequent-ui-event
scope: project
library: yes
---

# io-in-frequent-ui-event

The file is read once a second, in the thread that draws the window. On a slow drive typing stutters. Read in a worker thread and hand the text back.

## Wrong

```pascal Shop.Status.pas
unit Shop.Status;

interface

uses
  System.SysUtils, System.Classes, Vcl.ExtCtrls, Vcl.Forms;

type
  TStatusForm = class(TForm)
    PollTimer: TTimer;
    procedure PollTimerTimer(Sender: TObject);
  strict private
    procedure ShowStatus;
  end;

implementation

{$R *.dfm}

procedure TStatusForm.ShowStatus;
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile('status.txt', TEncoding.UTF8);
    Caption := Lines.Text;
  finally
    Lines.Free;
  end;
end;

procedure TStatusForm.PollTimerTimer(Sender: TObject);
begin
  ShowStatus;
end;

end.
```

```dfm Shop.Status.dfm
object StatusForm: TStatusForm
  ClientHeight = 200
  ClientWidth = 300
  object PollTimer: TTimer
    Interval = 1000
    OnTimer = PollTimerTimer
  end
end
```

## Right

```pascal Shop.Status.pas
unit Shop.Status;

interface

uses
  System.SysUtils, System.Classes, Vcl.ExtCtrls, Vcl.Forms;

type
  TStatusReader = class(TThread)
  strict private
    FText: string;
  protected
    procedure Execute; override;
  public
    property Text: string read FText;
  end;

  TStatusForm = class(TForm)
    PollTimer: TTimer;
    procedure PollTimerTimer(Sender: TObject);
  strict private
    procedure ShowStatus(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TStatusReader.Execute;
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    try
      Lines.LoadFromFile('status.txt', TEncoding.UTF8);
      FText := Lines.Text;
    except
      on E: EStreamError do
        FText := E.Message;
    end;
  finally
    Lines.Free;
  end;
end;

procedure TStatusForm.ShowStatus(Sender: TObject);
begin
  Caption := (Sender as TStatusReader).Text;
  PollTimer.Enabled := True;
end;

procedure TStatusForm.PollTimerTimer(Sender: TObject);
var
  Reader: TStatusReader;
begin
  PollTimer.Enabled := False;
  Reader := TStatusReader.Create(True);
  Reader.FreeOnTerminate := True;
  Reader.OnTerminate := ShowStatus;
  Reader.Start;
end;

end.
```

```dfm Shop.Status.dfm
object StatusForm: TStatusForm
  ClientHeight = 200
  ClientWidth = 300
  object PollTimer: TTimer
    Interval = 1000
    OnTimer = PollTimerTimer
  end
end
```

## Delphi 5

`strict private` came with Delphi 2005 and `Start` with Delphi 2010. In older versions write `private` and `Resume`, and call `LoadFromFile` without the encoding, which came with Delphi 2009.
