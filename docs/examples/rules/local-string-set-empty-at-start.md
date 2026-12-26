---
rule: local-string-set-empty-at-start
---

# local-string-set-empty-at-start

The compiler sets every local string to an empty text when the routine starts. The line does nothing, and the reader wonders which value it removes.

## Wrong

```pascal
function Greeting(const AName: string; AIsFormal: Boolean): string;
var
  Title: string;
begin
  Title := '';
  if AIsFormal then
    Title := 'Dear ';
  Result := Title + AName;
end;
```

## Right

```pascal
function Greeting(const AName: string; AIsFormal: Boolean): string;
var
  Title: string;
begin
  if AIsFormal then
    Title := 'Dear ';
  Result := Title + AName;
end;
```
