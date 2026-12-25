---
rule: is-not-operator
units: Vcl.StdCtrls
---

# is-not-operator

The word not stands far from the test it turns around, and without the parentheses the line means something else. "is not" of Delphi 13 reads as one test.

## Wrong

```pascal
procedure MarkDone(Sender: TObject);
begin
  if not (Sender is TButton) then
    Exit;
  TButton(Sender).Caption := 'Done';
end;
```

## Right

```pascal
procedure MarkDone(Sender: TObject);
begin
  if Sender is not TButton then
    Exit;
  TButton(Sender).Caption := 'Done';
end;
```

## Delphi 5

"is not" needs Delphi 13. In older versions `not (Sender is TButton)`, with the parentheses, is the right form.
