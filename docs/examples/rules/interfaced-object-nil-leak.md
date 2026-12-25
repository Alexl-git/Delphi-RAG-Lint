---
rule: interfaced-object-nil-leak
also: overwrite-before-read
---

# interfaced-object-nil-leak

An object reference does not count. Setting it to nil releases nothing, so the object is never destroyed.

## Wrong

```pascal
type
  ILogger = interface
    ['{4B1F6C3E-9A52-4E17-8D2B-6F0A1C7E5B93}']
  end;
  TLogger = class(TInterfacedObject, ILogger)
  public
    Level: Integer;
  end;

procedure Run;
var
  Logger: TLogger;
begin
  Logger := TLogger.Create;
  try
    Logger.Level := 1;
  finally
    Logger := nil;
  end;
end;
```

## Right

```pascal
type
  ILogger = interface
    ['{4B1F6C3E-9A52-4E17-8D2B-6F0A1C7E5B93}']
  end;
  TLogger = class(TInterfacedObject, ILogger)
  public
    Level: Integer;
  end;

procedure Run;
var
  Logger: TLogger;
begin
  Logger := TLogger.Create;
  try
    Logger.Level := 1;
  finally
    Logger.Free;
  end;
end;
```
