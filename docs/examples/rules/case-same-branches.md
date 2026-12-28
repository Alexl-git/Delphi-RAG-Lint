---
rule: case-same-branches
---

# case-same-branches

Two branches do the same. Either they belong together, or somebody copied one and forgot to change it. Labels in one line say that it is meant. A `case` that is a table, with one short statement per label, is not reported.

## Wrong

```pascal
type
  TSeason = (seSpring, seSummer, seAutumn, seWinter);

function HeatingHours(ASeason: TSeason): Integer;
begin
  case ASeason of
    seSpring:
      begin
        Result := 6;
        Writeln('heating at night');
      end;
    seSummer: Result := 0;
    seAutumn:
      begin
        Result := 6;
        Writeln('heating at night');
      end;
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
    seSpring, seAutumn:
      begin
        Result := 6;
        Writeln('heating at night');
      end;
    seSummer: Result := 0;
  else
    Result := 14;
  end;
end;
```
