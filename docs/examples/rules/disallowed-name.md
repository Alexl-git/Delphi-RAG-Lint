---
rule: disallowed-name
config: {"disallowed": {"names": [{"name": "Tmp", "reason": "say what the value is"}]}}
---

# disallowed-name

A rule of the team belongs into the configuration, not into a document. Here the team does not want the name Tmp, because it says nothing.

## Wrong

```pascal
procedure Exchange(var AFirst, ASecond: Integer);
var
  Tmp: Integer;
begin
  Tmp := AFirst;
  AFirst := ASecond;
  ASecond := Tmp;
end;
```

## Right

```pascal
procedure Exchange(var AFirst, ASecond: Integer);
var
  OldFirst: Integer;
begin
  OldFirst := AFirst;
  AFirst := ASecond;
  ASecond := OldFirst;
end;
```
