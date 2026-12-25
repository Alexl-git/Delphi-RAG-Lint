---
rule: not-implemented-stub
units: System.SysUtils
also: compiler-magic-comments
---

# not-implemented-stub

The method is declared and can be called, but every call fails. The gap shows only when a user reaches it.

## Wrong

```pascal
type
  TExporter = class
  public
    procedure ExportPdf;
  end;

procedure TExporter.ExportPdf;
begin
  raise ENotImplemented.Create('Not implemented');
end;
```

## Right

```pascal
type
  TExporter = class
  public
    procedure ExportCsv(const AFileName: string);
  end;

procedure TExporter.ExportCsv(const AFileName: string);
begin
  Writeln('export to ', AFileName);
end;
```
