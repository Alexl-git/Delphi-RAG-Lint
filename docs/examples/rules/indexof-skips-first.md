---
rule: indexof-skips-first
units: System.Classes
---

# indexof-skips-first

`IndexOf` of a list returns 0 for the first entry and -1 for none. `> 0` finds every entry but the first. `Pos` is different: it counts from 1 and returns 0 for none, and that is where the habit comes from.

## Wrong

```pascal
function IsBlocked(const ABlocked: TStrings; const AUser: string): Boolean;
begin
  Result := ABlocked.IndexOf(AUser) > 0;
end;
```

## Right

```pascal
function IsBlocked(const ABlocked: TStrings; const AUser: string): Boolean;
begin
  Result := ABlocked.IndexOf(AUser) >= 0;
end;
```
