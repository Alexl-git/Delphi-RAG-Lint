---
rule: legacy-tlist
units: System.Classes, System.Generics.Collections
---

# legacy-tlist

A TList takes any pointer, and the cast believes you. With TList<TPerson> the compiler refuses a wrong item, and no cast is needed.

## Wrong

```pascal
type
  TPerson = class
  strict private
    FAge: Integer;
  public
    property Age: Integer read FAge write FAge;
  end;

function AgeOfFirst(APeople: TList): Integer;
begin
  Result := TPerson(APeople[0]).Age;
end;
```

## Right

```pascal
type
  TPerson = class
  strict private
    FAge: Integer;
  public
    property Age: Integer read FAge write FAge;
  end;

function AgeOfFirst(APeople: TList<TPerson>): Integer;
begin
  Result := APeople[0].Age;
end;
```

## Delphi 5

Generics need Delphi 2009. In older versions write a small descendant of TList with a typed Items property, so that the cast stands in one place.
