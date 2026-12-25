---
rule: mismatched-alloc-free
---

# mismatched-alloc-free

New and Dispose belong together, and so do GetMem and FreeMem. FreeMem works here only by luck: as soon as somebody adds a string to the record, its text is never released.

## Wrong

```pascal
type
  PPoint3D = ^TPoint3D;
  TPoint3D = record
    X, Y, Z: Double;
  end;

procedure PrintOrigin;
var
  Point: PPoint3D;
begin
  New(Point);
  try
    Point^ := Default(TPoint3D);
    Writeln(Point^.X:0:2);
  finally
    FreeMem(Point);
  end;
end;
```

## Right

```pascal
type
  PPoint3D = ^TPoint3D;
  TPoint3D = record
    X, Y, Z: Double;
  end;

procedure PrintOrigin;
var
  Point: PPoint3D;
begin
  New(Point);
  try
    Point^ := Default(TPoint3D);
    Writeln(Point^.X:0:2);
  finally
    Dispose(Point);
  end;
end;
```
