---
rule: font-file-shipped
units: Winapi.Windows, System.SysUtils, Vcl.Graphics
---

# font-file-shipped

The program brings a copy of a font that comes with Windows. Microsoft's font FAQ says that you may not redistribute the Windows fonts. Naming the installed font is fine, and it is on the PC already. This is not legal advice.

## Wrong

```pascal
procedure UseReportFont(AFont: TFont);
begin
  if AddFontResource(PChar(ExtractFilePath(ParamStr(0)) + 'fonts\verdana.ttf')) = 0 then
    RaiseLastOSError;
  AFont.Name := 'Verdana';
end;
```

## Right

```pascal
procedure UseReportFont(AFont: TFont);
begin
  AFont.Name := 'Verdana';
end;
```
