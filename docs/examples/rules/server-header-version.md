---
rule: server-header-version
---

# server-header-version

A version number in the Server header tells an attacker which known flaws to try.

## Wrong

```pascal
type
  TResponse = class
  private
    FServer: string;
  public
    property Server: string read FServer write FServer;
  end;

procedure Prepare(AResponse: TResponse);
begin
  AResponse.Server := 'OrderService/2.4.1';
end;
```

## Right

```pascal
type
  TResponse = class
  private
    FServer: string;
  public
    property Server: string read FServer write FServer;
  end;

procedure Prepare(AResponse: TResponse);
begin
  AResponse.Server := 'OrderService';
end;
```
