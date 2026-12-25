---
rule: low-cohesion
no-proof: a class would need more unrelated method groups than the threshold
---

# low-cohesion

The methods use separate fields and do not call each other. Two classes share one name, and every change to one touches the file of the other.

## Wrong

```pascal
type
  TTools = class
  private
    FHits: Integer;
    FTitle: string;
  public
    procedure Count;
    procedure Rename(const ATitle: string);
  end;

procedure TTools.Count;
begin
  Inc(FHits);
end;

procedure TTools.Rename(const ATitle: string);
begin
  FTitle := ATitle;
end;
```

## Right

```pascal
type
  THitCounter = class
  private
    FHits: Integer;
  public
    procedure Count;
  end;

  TCaption = class
  private
    FTitle: string;
  public
    procedure Rename(const ATitle: string);
  end;

procedure THitCounter.Count;
begin
  Inc(FHits);
end;

procedure TCaption.Rename(const ATitle: string);
begin
  FTitle := ATitle;
end;
```
