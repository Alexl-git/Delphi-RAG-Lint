---
rule: rtl-result-discarded
units: System.SysUtils
---

# rtl-result-discarded

The function returns the new text and leaves its argument alone. The statement does nothing, and the blanks are still there when the name is saved.

## Wrong

```pascal
function CleanName(const AName: string): string;
begin
  Result := AName;
  Trim(Result);
end;
```

## Right

```pascal
function CleanName(const AName: string): string;
begin
  Result := Trim(AName);
end;
```
