---
rule: case-same-branches
---

# case-same-branches

Two branches do the same. Either they belong together, or somebody copied one and forgot to change it. Labels in one line say that it is meant.

## Wrong

```pascal
type
  TSeason = (seSpring, seSummer, seAutumn, seWinter);

function HeatingHours(ASeason: TSeason): Integer;
begin
  case ASeason of
    seSpring: Result := 6;
    seSummer: Result := 0;
    seAutumn: Result := 6;
  else
    Result := 14;
  end;
end;
```

## Right

```pascal
type
  TSeason = (seSpring, seSummer, seAutumn, seWinter);

function HeatingHours(ASeason: TSeason): Integer;
begin
  case ASeason of
    seSpring, seAutumn: Result := 6;
    seSummer: Result := 0;
  else
    Result := 14;
  end;
end;
```
