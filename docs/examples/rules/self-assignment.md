---
rule: self-assignment
also: unused-parameter
---

# self-assignment

Assigning a variable to itself does nothing. The intended source is another name, usually the field or the parameter.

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
