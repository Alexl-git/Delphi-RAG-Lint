---
rule: nil-then-used
scope: project
---

# nil-then-used

The branch runs only when the reference is nil, so the access inside it always fails.

## Wrong

```pascal
type
  TCounter = class
  private
    FHits: Integer;
  public
    procedure Reset;
    property Hits: Integer read FHits;
  end;

procedure TCounter.Reset;
begin
  FHits := 0;
end;

procedure Clear(ACounter: TCounter);
begin
  if ACounter = nil then
    ACounter.Reset;
end;
```

## Right

```pascal
type
  TCounter = class
  private
    FHits: Integer;
  public
    procedure Reset;
    property Hits: Integer read FHits;
  end;

procedure TCounter.Reset;
begin
  FHits := 0;
end;

procedure Clear(ACounter: TCounter);
begin
  if ACounter <> nil then
    ACounter.Reset;
end;
```
