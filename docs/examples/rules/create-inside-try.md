---
rule: create-inside-try
units: System.SysUtils, System.Classes
---

# create-inside-try

When Create raises, Lines was never assigned. The finally block then frees a random address, and the access violation hides the real error.

## Wrong

```pascal
procedure PrintFile(const AFileName: string);
var
  Lines: TStringList;
begin
  try
    Lines := TStringList.Create;
    Lines.LoadFromFile(AFileName, TEncoding.UTF8);
    Writeln(Lines.Text);
  finally
    Lines.Free;
  end;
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
