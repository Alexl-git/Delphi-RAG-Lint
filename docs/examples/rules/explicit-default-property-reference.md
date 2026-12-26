---
rule: explicit-default-property-reference
scope: project
---

# explicit-default-property-reference

Items is the default property, so the short form does the same and is the one that everybody writes.

## Wrong

```pascal
type
  TNames = class
  strict private
    function GetItem(AIndex: Integer): string;
  public
    property Items[AIndex: Integer]: string read GetItem; default;
  end;

function TNames.GetItem(AIndex: Integer): string;
begin
  Result := 'Name' + Char(Ord('0') + AIndex);
end;

function FirstName(ANames: TNames): string;
begin
  Result := ANames.Items[0];
end;
```

## Right

```pascal
type
  TNames = class
  strict private
    function GetItem(AIndex: Integer): string;
  public
    property Items[AIndex: Integer]: string read GetItem; default;
  end;

function TNames.GetItem(AIndex: Integer): string;
begin
  Result := 'Name' + Char(Ord('0') + AIndex);
end;

function FirstName(ANames: TNames): string;
begin
  Result := ANames[0];
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
