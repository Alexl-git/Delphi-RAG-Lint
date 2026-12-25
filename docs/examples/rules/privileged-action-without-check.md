---
rule: privileged-action-without-check
no-proof: the rule needs an authorization block in the lint configuration
---

# privileged-action-without-check

An action that only some users may run is reached without the check. Everybody who finds the menu item can run it.

## Wrong

```text
procedure TAdminForm.DeleteClick(Sender: TObject);
begin
  DeleteCustomer(CurrentId);
end;
```

## Right

```text
procedure TAdminForm.DeleteClick(Sender: TObject);
begin
  CheckRight(rightDeleteCustomer);
  DeleteCustomer(CurrentId);
end;
```
