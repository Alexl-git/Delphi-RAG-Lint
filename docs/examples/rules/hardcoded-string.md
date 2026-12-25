---
rule: hardcoded-string
units: Vcl.Dialogs
---

# hardcoded-string

Text inside a statement cannot be translated and is repeated wherever the same message is needed.

## Wrong

```pascal
procedure Warn;
begin
  ShowMessage('The file could not be saved');
end;
```

## Right

```pascal
resourcestring
  SSaveFailed = 'The file could not be saved';

procedure Warn;
begin
  ShowMessage(SSaveFailed);
end;
```
