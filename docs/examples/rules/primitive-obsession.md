---
rule: primitive-obsession
---

# primitive-obsession

Several parameters of the same simple type are easy to pass in the wrong order, and the compiler cannot help.

## Wrong

```pascal
function Volume(AWidth, AHeight, ADepth, AScale: Integer): Integer;
begin
  Result := AWidth * AHeight * ADepth * AScale;
end;
```

## Right

```pascal
type
  TBox = record
    Width: Integer;
    Height: Integer;
    Depth: Integer;
  end;

function Volume(const ABox: TBox; AScale: Integer): Integer;
begin
  Result := ABox.Width * ABox.Height * ABox.Depth * AScale;
end;
```
