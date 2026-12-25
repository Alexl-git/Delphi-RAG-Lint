---
rule: fillchar-args-swapped
---

# fillchar-args-swapped

The second argument of FillChar is the byte count and the third the fill value. Swapped, a count of zero bytes is filled and the buffer keeps its old content.

## Wrong

```pascal
type
  THeader = record
    Size: Integer;
    Flags: Integer;
  end;

procedure ResetHeader(var AHeader: THeader);
begin
  FillChar(AHeader, 0, SizeOf(AHeader));
end;
```

## Right

```pascal
type
  THeader = record
    Size: Integer;
    Flags: Integer;
  end;

procedure ResetHeader(var AHeader: THeader);
begin
  FillChar(AHeader, SizeOf(AHeader), 0);
end;
```
