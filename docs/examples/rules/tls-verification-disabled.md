---
rule: tls-verification-disabled
---

# tls-verification-disabled

Without certificate verification anybody on the network can pose as the server and read the traffic.

## Wrong

```pascal
type
  TVerifyModes = set of (vmPeer, vmClientOnce);

  TSslOptions = class
  private
    FVerifyMode: TVerifyModes;
  public
    property VerifyMode: TVerifyModes read FVerifyMode write FVerifyMode;
  end;

procedure Configure(ASslOptions: TSslOptions);
begin
  ASslOptions.VerifyMode := [];
end;
```

## Right

```pascal
type
  TVerifyModes = set of (vmPeer, vmClientOnce);

  TSslOptions = class
  private
    FVerifyMode: TVerifyModes;
  public
    property VerifyMode: TVerifyModes read FVerifyMode write FVerifyMode;
  end;

procedure Configure(ASslOptions: TSslOptions);
begin
  ASslOptions.VerifyMode := [vmPeer];
end;
```
