---
rule: di-register-after-build
units: Spring.Container
no-compile: needs Spring4D
---

# di-register-after-build

Build closes the list. What is registered afterwards is not connected, and Resolve raises an exception for a type that is plainly there in the source.

## Wrong

```pascal
type
  IClock = interface
    ['{4C6F1B2A-0D3E-4F5A-8B6C-7D8E9F0A1B01}']
  end;

  TClock = class(TInterfacedObject, IClock)
  end;

  ILog = interface
    ['{4C6F1B2A-0D3E-4F5A-8B6C-7D8E9F0A1B02}']
  end;

  TLog = class(TInterfacedObject, ILog)
  end;

procedure RegisterServices;
begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
  GlobalContainer.Build;
  GlobalContainer.RegisterType<TLog>.Implements<ILog>;
end;
```

## Right

```pascal
type
  IClock = interface
    ['{4C6F1B2A-0D3E-4F5A-8B6C-7D8E9F0A1B01}']
  end;

  TClock = class(TInterfacedObject, IClock)
  end;

  ILog = interface
    ['{4C6F1B2A-0D3E-4F5A-8B6C-7D8E9F0A1B02}']
  end;

  TLog = class(TInterfacedObject, ILog)
  end;

procedure RegisterServices;
begin
  GlobalContainer.RegisterType<TClock>.Implements<IClock>;
  GlobalContainer.RegisterType<TLog>.Implements<ILog>;
  GlobalContainer.Build;
end;
```
