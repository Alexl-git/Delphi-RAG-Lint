---
rule: di-registration-error-swallowed
units: System.SysUtils, Spring.Container
no-compile: needs Spring4D
also: try-except-swallowed, empty-on-handler
---

# di-registration-error-swallowed

A registration fails only when the program is wrong. The error is thrown away here, and the user gets a different one an hour later, in another place. Let the program stop at the start.

## Wrong

```pascal
type
  ILog = interface
    ['{8A5B3C1D-2E4F-4A6B-9C7D-1E2F3A4B5C01}']
  end;

  TLog = class(TInterfacedObject, ILog)
  end;

procedure RegisterServices;
begin
  try
    GlobalContainer.RegisterType<TLog>.Implements<ILog>;
  except
    on E: Exception do ;
  end;
end;
```

## Right

```pascal
type
  ILog = interface
    ['{8A5B3C1D-2E4F-4A6B-9C7D-1E2F3A4B5C01}']
  end;

  TLog = class(TInterfacedObject, ILog)
  end;

procedure RegisterServices;
begin
  GlobalContainer.RegisterType<TLog>.Implements<ILog>;
end;
```
