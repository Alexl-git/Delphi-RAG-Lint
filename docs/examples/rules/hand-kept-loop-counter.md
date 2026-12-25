---
rule: hand-kept-loop-counter
also: index-loop-to-for-in
---

# hand-kept-loop-counter

The second counter repeats the loop variable. It has to be initialised and raised by hand, and the two can drift apart.

## Wrong

```pascal
procedure Twice(const ASource: TArray<Integer>; var ATarget: TArray<Integer>);
var
  I, Used: Integer;
begin
  Used := 0;
  for I := 0 to High(ASource) do
  begin
    ATarget[Used] := ASource[I] * 2;
    Inc(Used);
  end;
end;
```

## Right

```pascal
procedure Twice(const ASource: TArray<Integer>; var ATarget: TArray<Integer>);
var
  I: Integer;
begin
  for I := 0 to High(ASource) do
    ATarget[I] := ASource[I] * 2;
end;
```

## Delphi 5

TArray came with Delphi 2009. In older versions declare the type: `type TValues = array of Integer`, with the element type that you need.
