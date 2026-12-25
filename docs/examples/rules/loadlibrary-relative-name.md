---
rule: loadlibrary-relative-name
units: Winapi.Windows, System.SysUtils
---

# loadlibrary-relative-name

Windows searches several folders for a bare DLL name. A file of that name placed in one of them is loaded and runs with the rights of your program.

## Wrong

```pascal
function LoadPlugin: HMODULE;
begin
  Result := LoadLibrary('plugin.dll');
end;
```

## Right

```pascal
function LoadPlugin: HMODULE;
begin
  Result := LoadLibrary(PChar(ExtractFilePath(ParamStr(0)) + 'plugin.dll'));
end;
```
