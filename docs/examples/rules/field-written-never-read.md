---
rule: field-written-never-read
scope: project
---

# field-written-never-read

The value is kept, but nobody ever asks for it. Either the line that should use it was forgotten, or the field is left over.

## Wrong

```pascal
type
  TImporter = class
  strict private
    FLastName: string;
  public
    procedure Add(const AName: string);
  end;

procedure TImporter.Add(const AName: string);
begin
  FLastName := AName;
  Writeln(AName);
end;
```

## Right

```pascal
type
  TImporter = class
  strict private
    FLastName: string;
  public
    procedure Add(const AName: string);
  end;

procedure TImporter.Add(const AName: string);
begin
  if AName <> FLastName then
    Writeln(AName);
  FLastName := AName;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
