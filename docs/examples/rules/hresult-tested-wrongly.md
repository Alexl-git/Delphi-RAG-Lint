---
rule: hresult-tested-wrongly
units: Winapi.Windows, Winapi.ActiveX
---

# hresult-tested-wrongly

S_OK is 0, so a Boolean cast reads success as False. The program reports an error exactly when the call worked.

## Wrong

```pascal
function ComReady: Boolean;
begin
  Result := Boolean(CoInitialize(nil));
end;
```

## Right

```pascal
function ComReady: Boolean;
begin
  Result := Succeeded(CoInitialize(nil));
end;
```
