---
rule: directive-not-restored
---

# directive-not-restored

The switch is needed for one routine and stays on for the rest of the file. Pointer arithmetic then compiles in places where it is a mistake.

## Wrong

```pascal
procedure ClearFirst;
begin
  Writeln('ready');
end;

{$POINTERMATH ON}
function SecondOf(AValues: PInteger): Integer;
begin
  Result := AValues[1];
end;
```

## Right

```pascal
procedure ClearFirst;
begin
  Writeln('ready');
end;

{$POINTERMATH ON}
function SecondOf(AValues: PInteger): Integer;
begin
  Result := AValues[1];
end;
{$POINTERMATH OFF}
```
