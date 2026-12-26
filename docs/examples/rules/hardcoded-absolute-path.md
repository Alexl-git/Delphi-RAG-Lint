---
rule: hardcoded-absolute-path
units: System.SysUtils, System.Classes, System.IOUtils
---

# hardcoded-absolute-path

A fixed drive and folder exist on the machine of the author. Elsewhere the call fails, or the program has no right to write there.

## Wrong

```pascal
procedure WriteReport(const AText: string);
begin
  TFile.WriteAllText('C:\Reports\summary.txt', AText, TEncoding.UTF8);
end;
```

## Right

```pascal
procedure WriteReport(const AFolder, AText: string);
begin
  TFile.WriteAllText(TPath.Combine(AFolder, 'summary.txt'), AText, TEncoding.UTF8);
end;
```

## Delphi 5

TPath and TFile came with Delphi 2010. In older versions ask Windows for the folder with SHGetSpecialFolderPath of the unit ShlObj, and write the text with a TStringList.
