---
rule: char-count-as-bytes
units: System.Classes
---

# char-count-as-bytes

Since Delphi 2009 a Char has two bytes. Length counts characters, WriteBuffer counts bytes, so only the first half of the text reaches the file.

## Wrong

```pascal
procedure WriteText(ATarget: TStream; const AText: string);
begin
  ATarget.WriteBuffer(PChar(AText)^, Length(AText));
end;
```

## Right

```pascal
procedure WriteText(ATarget: TStream; const AText: string);
begin
  ATarget.WriteBuffer(PChar(AText)^, Length(AText) * SizeOf(Char));
end;
```

## Delphi 5

A Char has one byte there, and both versions write the same. Write `SizeOf(Char)` anyway: the code then survives the update.
