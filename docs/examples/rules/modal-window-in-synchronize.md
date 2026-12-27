---
rule: modal-window-in-synchronize
scope: project
library: yes
---

# modal-window-in-synchronize

The thread waits until the user answers, and so does every other thread whose call stands behind this one in the queue. If the user is at lunch, the import stands still for an hour. Keep the text, and show it when the work is done.

## Wrong

```pascal
unit PriceImport;

interface

uses
  System.SysUtils, System.Classes;

type
  TPriceImport = class(TThread)
  private
    FMessage: string;
    procedure ShowError;
  protected
    procedure Execute; override;
  end;

implementation

uses
  Vcl.Dialogs;

procedure TPriceImport.ShowError;
begin
  ShowMessage(FMessage);
end;

procedure TPriceImport.Execute;
begin
  try
    FMessage := 'Line 3 has no number';
    Synchronize(ShowError);
  except
    on E: Exception do
      FMessage := E.Message;
  end;
end;

end.
```

## Right

```pascal
unit PriceImport;

interface

uses
  System.SysUtils, System.Classes;

type
  TPriceImport = class(TThread)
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

procedure TPriceImport.AddError;
begin
  FErrors.Add(FMessage);
end;

procedure TPriceImport.Execute;
begin
  try
    FMessage := 'Line 3 has no number';
    Synchronize(AddError);
  except
    on E: Exception do
      FMessage := E.Message;
  end;
end;

end.
```
