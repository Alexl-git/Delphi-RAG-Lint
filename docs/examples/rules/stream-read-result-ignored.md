---
rule: stream-read-result-ignored
units: System.Classes
---

# stream-read-result-ignored

Read may return fewer bytes than asked for, at the end of a file or on a pipe. The rest of the buffer keeps old data.

## Wrong

```pascal
procedure ReadHeader(AStream: TStream; var AHeader: array of Byte);
begin
  AStream.Read(AHeader[0], Length(AHeader));
end;
```

## Right

```pascal
procedure ReadHeader(AStream: TStream; var AHeader: array of Byte);
begin
  AStream.ReadBuffer(AHeader[0], Length(AHeader));
end;
```
