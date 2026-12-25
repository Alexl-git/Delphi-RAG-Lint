---
rule: onchange-assigns-own-control
no-proof: the rule needs a form file that binds the handler
---

# onchange-assigns-own-control

Assigning the control in its own change handler raises the event again. The handler calls itself, or the cursor jumps while the user types.

## Wrong

```text
procedure TSearchForm.CodeEditChange(Sender: TObject);
begin
  CodeEdit.Text := UpperCase(CodeEdit.Text);
end;
```

## Right

```text
procedure TSearchForm.CodeEditChange(Sender: TObject);
begin
  if CodeEdit.Text <> UpperCase(CodeEdit.Text) then
    CodeEdit.Text := UpperCase(CodeEdit.Text);
end;
```
