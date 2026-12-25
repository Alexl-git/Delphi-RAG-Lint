---
rule: enum-explicit-values-no-rtti
units: System.TypInfo
---

# enum-explicit-values-no-rtti

For an enumeration whose numbers do not count 0, 1, 2 the compiler keeps no names. GetEnumName and the streaming of forms do not work for it, and the error comes only at run time. Keep the plain enumeration and translate the numbers in one place.

## Wrong

```pascal
type
  THttpState = (hsOk = 200, hsNotFound = 404);

function StateText(AState: THttpState): string;
begin
  Result := if AState = hsOk then 'hsOk' else 'hsNotFound';
end;
```

## Right

```pascal
type
  THttpState = (hsOk, hsNotFound);

const
  HttpCodes: array[THttpState] of Integer = (200, 404);

function StateText(AState: THttpState): string;
begin
  Result := GetEnumName(TypeInfo(THttpState), Ord(AState));
end;
```
