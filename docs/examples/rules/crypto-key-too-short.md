---
rule: crypto-key-too-short
---

# crypto-key-too-short

A key of 512 bits is broken in hours on rented computers. 2048 bits cost you a moment once, when the parameters are made.

## Wrong

```pascal
function DH_generate_parameters_ex(ADh: Pointer; ABits, AGenerator: Integer; ACallback: Pointer): Integer; cdecl; external 'libcrypto-3-x64.dll';

function NewKeyExchange(ADh: Pointer): Boolean;
begin
  Result := DH_generate_parameters_ex(ADh, 512, 2, nil) = 1;
end;
```

## Right

```pascal
function DH_generate_parameters_ex(ADh: Pointer; ABits, AGenerator: Integer; ACallback: Pointer): Integer; cdecl; external 'libcrypto-3-x64.dll';

function NewKeyExchange(ADh: Pointer): Boolean;
begin
  Result := DH_generate_parameters_ex(ADh, 2048, 2, nil) = 1;
end;
```
