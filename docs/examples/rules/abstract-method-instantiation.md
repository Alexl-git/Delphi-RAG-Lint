---
rule: abstract-method-instantiation
also: abstract-method-not-overridden
units: System.SysUtils, System.Classes
scope: project
---

# abstract-method-instantiation

The class inherits an abstract method and does not implement it. The compiler only warns; the program stops with EAbstractError as soon as the method is called.

## Wrong

```pascal
type
  TExporter = class
  public
    procedure Save(ALines: TStrings); virtual; abstract;
  end;

  TCsvExporter = class(TExporter)
  end;

function NewExporter: TExporter;
begin
  Result := TCsvExporter.Create;
end;
```

## Right

```pascal
type
  TExporter = class
  public
    procedure Save(ALines: TStrings); virtual; abstract;
  end;

  TCsvExporter = class(TExporter)
  public
    procedure Save(ALines: TStrings); override;
  end;

procedure TCsvExporter.Save(ALines: TStrings);
begin
  ALines.SaveToFile('export.csv', TEncoding.UTF8);
end;

function NewExporter: TExporter;
begin
  Result := TCsvExporter.Create;
end;
```

## Delphi 5

TEncoding came with Delphi 2009. In older versions leave that parameter out; the file has the code page of Windows.
