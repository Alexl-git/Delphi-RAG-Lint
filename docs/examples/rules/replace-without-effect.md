---
rule: replace-without-effect
units: System.SysUtils
---

# replace-without-effect

Replacing a text by itself changes nothing. One of the two arguments is wrong.

## Wrong

```pascal
function ToDos(const AText: string): string;
begin
  Result := StringReplace(AText, #10, #10, [rfReplaceAll]);
end;
```

## Right

```pascal
function ToDos(const AText: string): string;
begin
  Result := StringReplace(AText, #10, #13#10, [rfReplaceAll]);
end;
```
