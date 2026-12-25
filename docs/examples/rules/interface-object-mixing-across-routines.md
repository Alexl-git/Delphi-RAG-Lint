---
rule: interface-object-mixing-across-routines
scope: project
---

# interface-object-mixing-across-routines

The routine takes the object as an interface and releases that reference when it returns, which destroys the object. The later Free frees it again.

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

procedure Consume(const ALogger: ILogger);
begin
  ALogger.Log;
end;

procedure Run;
var
  Logger: TLogger;
begin
  Logger := TLogger.Create;
  try
    Consume(Logger);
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

procedure Consume(const ALogger: ILogger);
begin
  ALogger.Log;
end;

procedure Run;
var
  Logger: ILogger;
begin
  Logger := TLogger.Create;
  Consume(Logger);
end;
```
