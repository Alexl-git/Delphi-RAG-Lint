---
rule: thread-writes-global-unlocked
units: System.Classes, System.SysUtils, System.SyncObjs
scope: project
also: mutable-global-variable
---

# thread-writes-global-unlocked

Another thread can read or write the variable at the same moment. The result is a lost update or a half-written value.

## Wrong

```pascal
type
  TScanner = class(TThread)
  private
    procedure ReadNext;
  protected
    procedure Execute; override;
  end;

var
  LastName: string;

procedure TScanner.ReadNext;
begin
  LastName := 'scanned';
end;

procedure TScanner.Execute;
begin
  try
    ReadNext;
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## Right

```pascal
type
  TScanner = class(TThread)
  private
    FLastName: string;
    procedure ReadNext;
  protected
    procedure Execute; override;
  public
    property LastName: string read FLastName;
  end;

procedure TScanner.ReadNext;
begin
  FLastName := 'scanned';
end;

procedure TScanner.Execute;
begin
  try
    ReadNext;
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```
