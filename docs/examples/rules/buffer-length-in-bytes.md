---
rule: buffer-length-in-bytes
units: Winapi.Windows, System.SysUtils
---

# buffer-length-in-bytes

`GetModuleFileName` wants the length of the buffer in characters. `SizeOf` gives bytes, and since Delphi 2009 a `Char` has two of them. Windows then believes that the buffer is twice as long as it is, and a long path is written over the variables behind it. With short texts nothing happens, so such a line can work for years.

## Wrong

```pascal
function ProgramFile: string;
var
  Buffer: array[0..MAX_PATH] of Char;
begin
  GetModuleFileName(HInstance, Buffer, SizeOf(Buffer));
  Result := Buffer;
end;
```

## Right

```pascal
function ProgramFile: string;
var
  Buffer: array[0..MAX_PATH] of Char;
begin
  GetModuleFileName(HInstance, Buffer, Length(Buffer));
  Result := Buffer;
end;
```
