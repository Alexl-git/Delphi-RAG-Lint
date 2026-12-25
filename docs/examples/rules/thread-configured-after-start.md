---
rule: thread-configured-after-start
units: System.Classes, System.SysUtils
scope: project
---

# thread-configured-after-start

A thread created with Create(False) is already running. A value set afterwards may arrive after Execute has read it.

## Wrong

```pascal
type
  TCopier = class(TThread)
  private
    FSource: string;
  protected
    procedure Execute; override;
  public
    property Source: string read FSource write FSource;
  end;

procedure TCopier.Execute;
begin
  try
    Writeln(FSource);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;

function StartCopy(const APath: string): TCopier;
begin
  Result := TCopier.Create(False);
  Result.Source := APath;
end;
```

## Right

```pascal
type
  TCopier = class(TThread)
  private
    FSource: string;
  protected
    procedure Execute; override;
  public
    property Source: string read FSource write FSource;
  end;

procedure TCopier.Execute;
begin
  try
    Writeln(FSource);
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;

function StartCopy(const APath: string): TCopier;
begin
  Result := TCopier.Create(True);
  Result.Source := APath;
  Result.Start;
end;
```
