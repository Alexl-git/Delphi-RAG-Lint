---
rule: boolean-result-returned-directly
also: ifthen-to-if-expression
---

# boolean-result-returned-directly

The comparison already gives True or False. The if only translates it into itself.

## Wrong

```pascal
function IsEmptyOrder(ALineCount: Integer): Boolean;
begin
  if ALineCount = 0 then
    Result := True
  else
    Result := False;
end;
```

## Right

```pascal
function IsEmptyOrder(ALineCount: Integer): Boolean;
begin
  Result := ALineCount = 0;
end;
```
