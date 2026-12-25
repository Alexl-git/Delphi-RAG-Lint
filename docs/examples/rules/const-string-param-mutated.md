---
rule: const-string-param-mutated
units: System.SysUtils
---

# const-string-param-mutated

const promises that the text stays as it is, so the compiler does not count this reference. Insert then changes the text of the caller, or writes into memory that is gone. Change a copy.

## Wrong

```pascal
function WithSign(const AAmount: string): string;
begin
  AAmount.Insert(0, '+');
  Result := AAmount;
end;
```

## Right

```pascal
function WithSign(const AAmount: string): string;
begin
  Result := AAmount;
  Insert('+', Result, 1);
end;
```
