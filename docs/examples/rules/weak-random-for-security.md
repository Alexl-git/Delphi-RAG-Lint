---
rule: weak-random-for-security
units: System.SysUtils
---

# weak-random-for-security

Random is predictable: from a few values the following ones can be computed. A token made with it can be guessed.

## Wrong

```pascal
function NewSessionToken: string;
var
  Token: Integer;
begin
  Token := Random(MaxInt);
  Result := IntToHex(Token, 8);
end;
```

## Right

```pascal
function NewSessionToken: string;
var
  Token: TGUID;
begin
  CreateGUID(Token);
  Result := GUIDToString(Token);
end;
```
