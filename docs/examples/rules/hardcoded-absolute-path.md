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
