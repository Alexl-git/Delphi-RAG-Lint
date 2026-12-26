---
rule: path-concat-without-delimiter
units: System.SysUtils, System.IOUtils
---

# path-concat-without-delimiter

The folder comes without a trailing backslash, so the two names run together and name a file that does not exist.

## Wrong

```pascal
function LogFile: string;
begin
  Result := ExtractFileDir(ParamStr(0)) + 'app.log';
end;
```

## Right

```pascal
function LogFile: string;
begin
  Result := TPath.Combine(ExtractFileDir(ParamStr(0)), 'app.log');
end;
```

## Delphi 5

TFile and TPath came with Delphi 2010. Read and write the text with a TStringList, and join a folder and a name with `IncludeTrailingBackslash(Folder) + Name`.
