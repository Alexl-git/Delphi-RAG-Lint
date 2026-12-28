---
rule: self-assignment
also: unused-parameter
---

# self-assignment

Assigning a variable to itself does nothing. The intended source is another name, usually the field or the parameter.

`lint-all` also reports a property that gets its own field, or the field its own property, as in `with Dest as TBox do Width := FWidth`: both names mean
`Dest`, and nothing is copied.

## Wrong

```pascal
type
  TBox = class
  private
    FWidth: Integer;
  public
    procedure Resize(AWidth: Integer);
    property Width: Integer read FWidth;
  end;

procedure TBox.Resize(AWidth: Integer);
begin
  FWidth := FWidth;
end;
```

## Right

```pascal
type
  TBox = class
  private
    FWidth: Integer;
  public
    procedure Resize(AWidth: Integer);
    property Width: Integer read FWidth;
  end;

procedure TBox.Resize(AWidth: Integer);
begin
  FWidth := AWidth;
end;
```
