---
rule: member-could-be-private
scope: project
---

# member-could-be-private

A public member is a promise to other units. Nobody else uses this one, but everybody has to assume that somebody does.

## Wrong

```pascal
type
  TCounter = class
  public
    procedure Check;
    procedure Run;
  end;

procedure TCounter.Check;
begin
  Writeln('check');
end;

procedure TCounter.Run;
begin
  Check;
end;
```

## Right

```pascal
type
  TCounter = class
  private
    procedure Check;
  public
    procedure Run;
  end;

procedure TCounter.Check;
begin
  Writeln('check');
end;

procedure TCounter.Run;
begin
  Check;
end;
```
