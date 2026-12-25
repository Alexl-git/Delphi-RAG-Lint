---
rule: interface-object-mixing
scope: project
---

# interface-object-mixing

The interface releases the object when its last reference goes. A manual Free then destroys it a second time, or first.

## Wrong

```pascal
type
  ILogger = interface
    ['{4B1F6C3E-9A52-4E17-8D2B-6F0A1C7E5B93}']
    procedure Log;
  end;
  TLogger = class(TInterfacedObject, ILogger)
    procedure Log;
  end;

procedure TLogger.Log;
begin
  Writeln('x');
end;

procedure Run;
var
  Logger: TLogger;
  Intf: ILogger;
begin
  Logger := TLogger.Create;
  try
    Intf := Logger;
    Intf.Log;
  finally
    Logger.Free;
  end;
end;
```

## Right

```pascal
type
  ILogger = interface
    ['{4B1F6C3E-9A52-4E17-8D2B-6F0A1C7E5B93}']
    procedure Log;
  end;
  TLogger = class(TInterfacedObject, ILogger)
    procedure Log;
  end;

procedure TLogger.Log;
begin
  Writeln('x');
end;

procedure Run;
var
  Logger: ILogger;
begin
  Logger := TLogger.Create;
  Logger.Log;
end;
```
