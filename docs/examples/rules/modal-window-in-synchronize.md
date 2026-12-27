---
rule: modal-window-in-synchronize
scope: project
library: yes
---

# modal-window-in-synchronize

The thread waits until the user answers, and so does every other thread whose call stands behind this one in the queue. If the user is at lunch, the import stands still for an hour. Keep the text, and show it when the work is done.

## Wrong

```pascal
unit ImportThread;

interface

uses
  System.Classes;

type
  TImportThread = class(TThread)
  private
    FMessage: string;
    procedure ShowError;
  protected
    procedure Execute; override;
  end;

implementation

uses
  Vcl.Dialogs;

procedure TImportThread.ShowError;
begin
  ShowMessage(FMessage);
end;

procedure TImportThread.Execute;
begin
  try
    FMessage := 'Line 3 has no number';
    Synchronize(ShowError);
  except
    on E: EThread do
      FMessage := E.Message;
  end;
end;

end.
```

## Right

```pascal
unit ImportThread;

interface

uses
  System.Classes;

type
  TImportThread = class(TThread)
  private
    FMessage: string;
    FErrors: TStrings;
    procedure AddError;
  protected
    procedure Execute; override;
  public
    property Errors: TStrings read FErrors write FErrors;
  end;

implementation

procedure TImportThread.AddError;
begin
  FErrors.Add(FMessage);
end;

procedure TImportThread.Execute;
begin
  try
    FMessage := 'Line 3 has no number';
    Synchronize(AddError);
  except
    on E: EThread do
      FMessage := E.Message;
  end;
end;

end.
```
