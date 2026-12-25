---
rule: stream-position-not-reset
units: System.Classes, System.SysUtils
---

# stream-position-not-reset

After writing, the position is at the end. Reading from there gives nothing.

## Wrong

```pascal
procedure Show(const AData: TBytes; ATarget: TStrings);
var
  Stream: TMemoryStream;
begin
  Stream := TMemoryStream.Create;
  try
    Stream.WriteBuffer(AData[0], Length(AData));
    ATarget.LoadFromStream(Stream);
  finally
    Stream.Free;
  end;
end;
```

## Right

```pascal
procedure Show(const AData: TBytes; ATarget: TStrings);
var
  Stream: TMemoryStream;
begin
  Stream := TMemoryStream.Create;
  try
    Stream.WriteBuffer(AData[0], Length(AData));
    Stream.Position := 0;
    ATarget.LoadFromStream(Stream);
  finally
    Stream.Free;
  end;
end;
```
