---
rule: exhaustive-enum-case
---

# exhaustive-enum-case

A lost parcel gets no text at all. When a state is added later, nobody finds this place. Name every value, or add an else that says what happens to the rest.

## Wrong

```pascal
type
  TParcelState = (psSent, psArrived, psLost);

procedure PrintState(AState: TParcelState);
begin
  case AState of
    psSent: Writeln('on its way');
    psArrived: Writeln('arrived');
  end;
end;
```

## Right

```pascal
type
  TParcelState = (psSent, psArrived, psLost);

procedure PrintState(AState: TParcelState);
begin
  case AState of
    psSent: Writeln('on its way');
    psArrived: Writeln('arrived');
    psLost: Writeln('lost, please call us');
  end;
end;
```
