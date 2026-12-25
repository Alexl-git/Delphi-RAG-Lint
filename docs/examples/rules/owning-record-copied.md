---
rule: owning-record-copied
units: System.SysUtils, System.Classes
---

# owning-record-copied

Both records hold the same object. When the second one is closed, the first one points to freed memory.

## Wrong

```pascal
type
  TBuffer = record
    Lines: TStringList;
    procedure Done;
  end;

procedure TBuffer.Done;
begin
  FreeAndNil(Lines);
end;

procedure Run(var AFirst: TBuffer);
var
  Second: TBuffer;
begin
  Second := AFirst;
  Second.Done;
end;
```

## Right

```pascal
type
  TBuffer = record
    Lines: TStringList;
    procedure Done;
  end;

procedure TBuffer.Done;
begin
  FreeAndNil(Lines);
end;

procedure Run(var AFirst: TBuffer);
begin
  AFirst.Done;
end;
```
