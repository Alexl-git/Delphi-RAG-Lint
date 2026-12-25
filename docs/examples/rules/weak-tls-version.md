---
rule: weak-tls-version
---

# weak-tls-version

TLS 1.0 and 1.1 have known weaknesses and servers stop accepting them.

## Wrong

```pascal
type
  TSslVersion = (sslvTLSv1, sslvTLSv1_2);

  TSslOptions = class
    Method: TSslVersion;
  end;

  THandler = class
    SSLOptions: TSslOptions;
  end;

procedure Configure(AHandler: THandler);
begin
  AHandler.SSLOptions.Method := sslvTLSv1;
end;
```

## Right

```pascal
type
  TSslVersion = (sslvTLSv1, sslvTLSv1_2);

  TSslOptions = class
    Method: TSslVersion;
  end;

  THandler = class
    SSLOptions: TSslOptions;
  end;

procedure Configure(AHandler: THandler);
begin
  AHandler.SSLOptions.Method := sslvTLSv1_2;
end;
```
