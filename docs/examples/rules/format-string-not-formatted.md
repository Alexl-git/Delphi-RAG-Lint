---
rule: format-string-not-formatted
units: System.SysUtils
also: format-argument-count
---

# format-string-not-formatted

Without a placeholder Format drops the arguments. The user sees the text and never the value that was meant to be in it.

## Wrong

```pascal
function MissingMessage(const AFileName: string): string;
begin
  Result := Format('File not found', [AFileName]);
end;
```

## Right

```pascal
function MissingMessage(const AFileName: string): string;
begin
  Result := Format('File not found: %s', [AFileName]);
end;
```
