---
rule: unprotected-object-free
units: System.SysUtils, System.Classes
---

# unprotected-object-free

When LoadFromFile raises, for example because the file is missing, the line with Free is never reached and the list leaks.

## Wrong

```pascal
procedure PrintFile(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  Lines.LoadFromFile(AFileName, TEncoding.UTF8);
  Writeln(Lines.Text);
  Lines.Free;
end;
```

## Right

```pascal
procedure PrintFile(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(AFileName, TEncoding.UTF8);
    Writeln(Lines.Text);
  finally
    Lines.Free;
  end;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.
