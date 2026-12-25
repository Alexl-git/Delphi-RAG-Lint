---
rule: member-hides-ancestor-member
scope: project
---

# member-hides-ancestor-member

The class now has two fields of the same name. Base class code writes one of them and new code reads the other.

## Wrong

```pascal
type
  TShape = class
  protected
    FName: string;
  end;
  TSquare = class(TShape)
  private
    FName: string;
  public
    procedure Rename(const AName: string);
    function Title: string;
  end;

procedure TSquare.Rename(const AName: string);
begin
  FName := AName;
end;

function TSquare.Title: string;
begin
  Result := FName;
end;
```

## Right

```pascal
type
  TShape = class
  protected
    FName: string;
  end;
  TSquare = class(TShape)
  public
    procedure Rename(const AName: string);
    function Title: string;
  end;

procedure TSquare.Rename(const AName: string);
begin
  FName := AName;
end;

function TSquare.Title: string;
begin
  Result := FName;
end;
```
