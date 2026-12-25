---
rule: predictable-cipher-iv
---

# predictable-cipher-iv

System.Random is a simple formula. Whoever sees a few values can compute the next vector and attack the encrypted data.

## Wrong

```pascal
procedure FillVector(var AIV: array of Byte);
var
  I: Integer;
begin
  for I := 0 to High(AIV) do
    AIV[I] := Random(256);
end;
```

## Right

```pascal
unit Ex_predictable_cipher_iv;

interface

procedure FillVector(var AIV: array of Byte);

implementation

uses
  System.SysUtils;

function RandomBytes(var ABuffer: Byte; ACount: Integer): Integer; cdecl;
  external 'libcrypto-3-x64.dll' name 'RAND_bytes';

procedure FillVector(var AIV: array of Byte);
begin
  if RandomBytes(AIV[0], Length(AIV)) <> 1 then
    raise EInvalidOpException.Create('No random data');
end;

end.
```
