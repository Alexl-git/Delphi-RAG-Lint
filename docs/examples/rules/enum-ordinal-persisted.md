---
rule: enum-ordinal-persisted
units: System.Classes
scope: project
---

# enum-ordinal-persisted

The file holds the number of the value. Put a new state in the middle, and all old files say something different. Written numbers stay the same.

## Wrong

```pascal
type
  TOrderState = (osOpen, osShipped, osPaid);

procedure SaveState(AStream: TStream; AState: TOrderState);
var
  Value: Integer;
begin
  Value := Ord(AState);
  AStream.WriteBuffer(Value, SizeOf(Value));
end;
```

## Right

```pascal
type
  TOrderState = (osOpen = 0, osShipped = 1, osPaid = 2);

procedure SaveState(AStream: TStream; AState: TOrderState);
var
  Value: Integer;
begin
  Value := Ord(AState);
  AStream.WriteBuffer(Value, SizeOf(Value));
end;
```

## Delphi 5

Values with a number came with Delphi 6. In older versions translate with a case statement: `osPaid: Value := 2`.
