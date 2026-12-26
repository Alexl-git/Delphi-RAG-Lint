---
rule: mixed-and-or-without-brackets
---

# mixed-and-or-without-brackets

In Pascal, and binds tighter than or. The first version lets everybody in who is an administrator, also with a locked account, and nobody sees it in the review.

## Wrong

```pascal
function MayOpen(AIsOwner, AIsAdmin, AIsLocked: Boolean): Boolean;
begin
  Result := AIsAdmin or AIsOwner and not AIsLocked;
end;
```

## Right

```pascal
function MayOpen(AIsOwner, AIsAdmin, AIsLocked: Boolean): Boolean;
begin
  Result := (AIsAdmin or AIsOwner) and not AIsLocked;
end;
```
