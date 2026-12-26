---
rule: low-cohesion
scope: project
config: {"thresholds": {"low-cohesion": 1}}
---

# low-cohesion

The methods use separate fields and do not call each other. Two classes share one name, and every change to one touches the file of the other. The default limit is high; the example allows one group of methods.

## Wrong

```pascal
type
  TTools = class
  private
    FHits: Integer;
    FTitle: string;
  public
    function Count: Integer;
    function Title: string;
  end;

function TTools.Count: Integer;
begin
  Inc(FHits);
  Result := FHits;
end;

function TTools.Title: string;
begin
  FTitle := Copy(FTitle, 1, 40);
  Result := FTitle;
end;
```

## Right

```pascal
type
  THitCounter = class
  private
    FHits: Integer;
  public
    function Count: Integer;
  end;

  TCaption = class
  private
    FTitle: string;
  public
    function Title: string;
  end;

function THitCounter.Count: Integer;
begin
  Inc(FHits);
  Result := FHits;
end;

function TCaption.Title: string;
begin
  FTitle := Copy(FTitle, 1, 40);
  Result := FTitle;
end;
```
