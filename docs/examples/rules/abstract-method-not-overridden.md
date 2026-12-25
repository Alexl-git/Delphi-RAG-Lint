---
rule: abstract-method-not-overridden
units: System.SysUtils, System.Classes
scope: project
---

# abstract-method-not-overridden

The class looks finished, but one inherited method has no body. Whoever creates it gets a compiler warning at best, and EAbstractError when the method is called.

## Wrong

```pascal
type
  TExporter = class
  public
    procedure Save(const AText: string); virtual; abstract;
  end;

  TCsvExporter = class(TExporter)
  public
    function FileExtension: string;
  end;

function TCsvExporter.FileExtension: string;
begin
  Result := '.csv';
end;
```

## Right

```pascal
type
  TExporter = class
  public
    procedure Save(const AText: string); virtual; abstract;
  end;

  TCsvExporter = class(TExporter)
  public
    function FileExtension: string;
    procedure Save(const AText: string); override;
  end;

function TCsvExporter.FileExtension: string;
begin
  Result := '.csv';
end;

procedure TCsvExporter.Save(const AText: string);
begin
  Writeln('export' + FileExtension + ': ' + AText);
end;
```
