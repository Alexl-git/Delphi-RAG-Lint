---
rule: file-read-locks-others
units: System.Classes, System.SysUtils
---

# file-read-locks-others

`fmOpenRead` without a share mode opens the file for this program alone. While it is open, nobody else can open it, and the line itself fails when another program has the file open, even for reading. `fmShareDenyWrite` lets others read. `fmShareDenyNone` also reads a file that another program still writes, such as a log.

## Wrong

```pascal
procedure ReadPrices(const AFile: string; AList: TStrings);
var
  Stream: TFileStream;
begin
  Stream := TFileStream.Create(AFile, fmOpenRead);
  try
    AList.LoadFromStream(Stream);
  finally
    Stream.Free;
  end;
end;
```

## Right

```pascal
procedure ReadPrices(const AFile: string; AList: TStrings);
var
  Stream: TFileStream;
begin
  Stream := TFileStream.Create(AFile, fmOpenRead or fmShareDenyWrite);
  try
    AList.LoadFromStream(Stream);
  finally
    Stream.Free;
  end;
end;
```
