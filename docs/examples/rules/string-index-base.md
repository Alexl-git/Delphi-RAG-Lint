---
rule: string-index-base
---

# string-index-base

String positions start at 1, and Pos returns 0 when it finds nothing. A test against -1 is always the same answer.

## Wrong

```pascal
function DomainOf(const AMail: string): string;
begin
  Result := '';
  if Pos('@', AMail) <> -1 then
    Result := Copy(AMail, Pos('@', AMail) + 1, MaxInt);
end;
```

## Right

```pascal
function DomainOf(const AMail: string): string;
begin
  Result := '';
  if Pos('@', AMail) > 0 then
    Result := Copy(AMail, Pos('@', AMail) + 1, MaxInt);
end;
```
