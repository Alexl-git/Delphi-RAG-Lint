---
rule: free-then-nil-to-freeandnil
units: System.SysUtils, System.Classes
---

# free-then-nil-to-freeandnil

Two statements that belong together can be separated by a later edit. FreeAndNil states the intent in one call and clears the variable even if the destructor raises.

## Wrong

```pascal
procedure ReleaseCache(var ACache: TStringList);
begin
  ACache.Free;
  ACache := nil;
end;
```

## Right

```pascal
procedure ReleaseCache(var ACache: TStringList);
begin
  FreeAndNil(ACache);
end;
```
