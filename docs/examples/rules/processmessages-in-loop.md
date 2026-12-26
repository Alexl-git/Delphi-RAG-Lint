---
rule: processmessages-in-loop
units: System.SysUtils, System.Classes, Vcl.Forms
---

# processmessages-in-loop

Every pass can run another event, also one that changes the data of this loop or closes the form.

## Wrong

```pascal
procedure Import(ACount: Integer; const AStep: TProc<Integer>);
var
  I: Integer;
begin
  for I := 1 to ACount do
  begin
    AStep(I);
    Application.ProcessMessages;
  end;
end;
```

## Right

```pascal
procedure Import(ACount: Integer; const AStep: TProc<Integer>);
begin
  TThread.CreateAnonymousThread(
    procedure
    var
      I: Integer;
    begin
      try
        for I := 1 to ACount do
          AStep(I);
      except
        on E: Exception do
          Application.HandleException(E);
      end;
    end).Start;
end;
```

## Delphi 5

In older versions write a class that descends from TThread and put the work into its Execute. Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.
