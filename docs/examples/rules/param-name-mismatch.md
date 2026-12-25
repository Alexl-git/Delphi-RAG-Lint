---
rule: param-name-mismatch
wrong-no-compile: the compiler reports E2037 for the changed name
---

# param-name-mismatch

The declaration and the body give the parameter different names. Help texts show one, the code uses the other.

## Wrong

```pascal
type
  TRoom = class
  public
    function Area(AWidth, AHeight: Integer): Integer;
  end;

function TRoom.Area(ALength, AHeight: Integer): Integer;
begin
  Result := ALength * AHeight;
end;
```

## Right

```pascal
type
  TRoom = class
  public
    function Area(AWidth, AHeight: Integer): Integer;
  end;

function TRoom.Area(AWidth, AHeight: Integer): Integer;
begin
  Result := AWidth * AHeight;
end;
```
