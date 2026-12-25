---
rule: di-service-locator
scope: project
no-compile: needs Spring4D
---

# di-service-locator

The constructor says that the class needs nothing, and the first call fails because the container does not know the log. When the constructor asks for it, everybody sees it, and a test can hand over its own log.

## Wrong

```pascal
unit Orders;

interface

type
  ILog = interface
    ['{B7C8D9E0-F1A2-4B3C-8D4E-5F6A7B8C9D01}']
    procedure Write(const AText: string);
  end;

  TOrders = class
  public
    procedure Save;
  end;

implementation

uses
  Spring.Container;

procedure TOrders.Save;
begin
  GlobalContainer.Resolve<ILog>.Write('saved');
end;

end.
```

## Right

```pascal
unit Orders;

interface

type
  ILog = interface
    ['{B7C8D9E0-F1A2-4B3C-8D4E-5F6A7B8C9D01}']
    procedure Write(const AText: string);
  end;

  TOrders = class
  strict private
    FLog: ILog;
  public
    constructor Create(const ALog: ILog);
    procedure Save;
  end;

implementation

constructor TOrders.Create(const ALog: ILog);
begin
  inherited Create;
  FLog := ALog;
end;

procedure TOrders.Save;
begin
  FLog.Write('saved');
end;

end.
```
