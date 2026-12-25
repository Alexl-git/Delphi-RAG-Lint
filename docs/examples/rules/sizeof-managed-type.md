---
rule: sizeof-managed-type
units: System.Classes
---

# sizeof-managed-type

SizeOf of a string or dynamic array is the size of its pointer, 4 or 8 bytes, whatever the text or array holds.

## Wrong

```pascal
procedure SaveName(AStream: TStream; const AName: string);
begin
  AStream.WriteBuffer(PChar(AName)^, SizeOf(AName));
end;
```

## Right

```pascal
procedure SaveName(AStream: TStream; const AName: string);
begin
  AStream.WriteBuffer(PChar(AName)^, Length(AName) * SizeOf(Char));
end;
```
