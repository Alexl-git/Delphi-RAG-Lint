---
rule: boolean-comparison-precedence
also: boolean-comparison-true
---

# boolean-comparison-precedence

"and" binds tighter than "=", so this means (AActive and ALocked) = False. A user who is neither active nor locked may log in.

## Wrong

```pascal
function MayLogIn(AActive, ALocked: Boolean): Boolean;
begin
  Result := AActive and ALocked = False;
end;
```

## Right

```pascal
function MayLogIn(AActive, ALocked: Boolean): Boolean;
begin
  Result := AActive and not ALocked;
end;
```
