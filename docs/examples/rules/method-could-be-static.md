---
rule: method-could-be-static
---

# method-could-be-static

The method uses nothing of the object. As a class function it can be called without creating one, and it says so.

## Wrong

```pascal
type
  TTax = class
  public
    function Gross(ANet: Integer): Integer;
  end;

function TTax.Gross(ANet: Integer): Integer;
begin
  Result := ANet * 2;
end;
```

## Right

```pascal
type
  TTax = class
  public
    class function Gross(ANet: Integer): Integer; static;
  end;

class function TTax.Gross(ANet: Integer): Integer;
begin
  Result := ANet * 2;
end;
```

## Delphi 5

The directive `static` came with Delphi 2006. In older versions leave it out: a class function works without it.
