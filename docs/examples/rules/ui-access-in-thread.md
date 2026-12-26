---
rule: ui-access-in-thread
units: System.Classes, System.SysUtils, Vcl.StdCtrls
---

# ui-access-in-thread

The VCL may only be used from the main thread. From another thread the access works most of the time and crashes now and then.

## Wrong

```pascal
type
  TLoadThread = class(TThread)
  private
    FStatus: TLabel;
  protected
    procedure Execute; override;
  end;

procedure TLoadThread.Execute;
begin
  try
    FStatus.Caption := 'done';
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## Right

```pascal
type
  TLoadThread = class(TThread)
  private
    FStatus: TLabel;
  protected
    procedure Execute; override;
  end;

procedure TLoadThread.Execute;
begin
  try
    Synchronize(
      procedure
      begin
        FStatus.Caption := 'done';
      end);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## Delphi 5

Anonymous methods came with Delphi 2009. In older versions pass a method: `type TWork = procedure of object`.
