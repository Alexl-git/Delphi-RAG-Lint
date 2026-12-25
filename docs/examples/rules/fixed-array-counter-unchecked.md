---
rule: fixed-array-counter-unchecked
---

# fixed-array-counter-unchecked

Nothing stops the counter at the size of the array. The 101st value overwrites the memory behind it.

## Wrong

```pascal
type
  TLog = class
  private
    FItems: array[0..99] of Integer;
  public
    procedure Load(const AValues: TArray<Integer>);
  end;

procedure TLog.Load(const AValues: TArray<Integer>);
var
  Count: Integer;
  Value: Integer;
begin
  Count := 0;
  for Value in AValues do
  begin
    FItems[Count] := Value;
    Inc(Count);
  end;
end;
```

## Right

```pascal
type
  TLog = class
  private
    FItems: array[0..99] of Integer;
  public
    procedure Load(const AValues: TArray<Integer>);
  end;

procedure TLog.Load(const AValues: TArray<Integer>);
var
  Count: Integer;
  Value: Integer;
begin
  Count := 0;
  for Value in AValues do
  begin
    if Count > High(FItems) then
      Break;
    FItems[Count] := Value;
    Inc(Count);
  end;
end;
```
