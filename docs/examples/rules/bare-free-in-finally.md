---
rule: bare-free-in-finally
units: System.SysUtils, System.Classes
also: object-leak
---

# bare-free-in-finally

In a method, Free alone means Self.Free. The exporter destroys itself, the next access crashes, and the list leaks.

## Wrong

```pascal
type
  TExporter = class
  public
    procedure Save(const AFileName: string);
  end;

procedure TExporter.Save(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.Add('export');
    Lines.SaveToFile(AFileName, TEncoding.UTF8);
  finally
    Free;
  end;
end;
```

## Right

```pascal
type
  TExporter = class
  public
    procedure Save(const AFileName: string);
  end;

procedure TExporter.Save(const AFileName: string);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.Add('export');
    Lines.SaveToFile(AFileName, TEncoding.UTF8);
  finally
    Lines.Free;
  end;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.
