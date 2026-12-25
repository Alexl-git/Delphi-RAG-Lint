---
rule: reserved-word-casing
---

# reserved-word-casing

Delphi writes reserved words in lower case. Other spellings make a unit look like two authors wrote it and disturb text searches.

## Wrong

```pascal
function IsEven(AValue: Integer): Boolean;
Begin
  Result := AValue mod 2 = 0;
End;
```

## Right

```pascal
function IsEven(AValue: Integer): Boolean;
begin
  Result := AValue mod 2 = 0;
end;
```
