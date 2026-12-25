---
rule: empty-case-branch
---

# empty-case-branch

Is nothing to do for a lost parcel, or did somebody forget it? The reader cannot know. If it is meant, say so.

## Wrong

```pascal
type
  TParcelState = (psSent, psArrived, psLost);

procedure PrintState(AState: TParcelState);
begin
  case AState of
    psSent: Writeln('on its way');
    psArrived: Writeln('arrived');
    psLost: ;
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
