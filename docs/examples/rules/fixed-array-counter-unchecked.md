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

## Delphi 5

The loop `for .. in` came with Delphi 2005. In older versions count: `for I := 0 to Count - 1`, or `for I := Low(Values) to High(Values)` for an array. TArray came with Delphi 2009. In older versions declare the type: `type TValues = array of Integer`, with the element type that you need.
