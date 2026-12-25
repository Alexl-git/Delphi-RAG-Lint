---
rule: separate-query-from-modifier
---

# separate-query-from-modifier

A function that also changes something cannot be called just to ask. Calling it twice gives two answers.

## Wrong

```pascal
type
  TCounter = class
  private
    FCount: Integer;
  public
    function BumpAndGet: Integer;
  end;

function TCounter.BumpAndGet: Integer;
begin
  FCount := FCount + 1;
  Result := FCount;
end;
```

## Right

```pascal
type
  TCounter = class
  private
    FCount: Integer;
  public
    procedure Bump;
    function Current: Integer;
  end;

procedure TCounter.Bump;
begin
  FCount := FCount + 1;
end;

function TCounter.Current: Integer;
begin
  Result := FCount;
end;
```
