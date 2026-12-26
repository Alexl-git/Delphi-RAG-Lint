---
rule: var-param-could-be-out
scope: project
---

# var-param-could-be-out

var tells the caller to bring a value. Nobody reads it: the caller sets a start value for nothing and has to look into the routine to find that out.

## Wrong

```pascal
type
  TGrid = class
  private
    FColumnWidth: Integer;
    FRowHeight: Integer;
  public
    constructor Create(AColumnWidth, ARowHeight: Integer);
    procedure CellAt(AX, AY: Integer; var AColumn, ARow: Integer);
  end;

constructor TGrid.Create(AColumnWidth, ARowHeight: Integer);
begin
  inherited Create;
  FColumnWidth := AColumnWidth;
  FRowHeight := ARowHeight;
end;

procedure TGrid.CellAt(AX, AY: Integer; var AColumn, ARow: Integer);
begin
  AColumn := AX div FColumnWidth;
  ARow := AY div FRowHeight;
end;
```

## Right

```pascal
type
  TGrid = class
  private
    FColumnWidth: Integer;
    FRowHeight: Integer;
  public
    constructor Create(AColumnWidth, ARowHeight: Integer);
    procedure CellAt(AX, AY: Integer; out AColumn, ARow: Integer);
  end;

constructor TGrid.Create(AColumnWidth, ARowHeight: Integer);
begin
  inherited Create;
  FColumnWidth := AColumnWidth;
  FRowHeight := ARowHeight;
end;

procedure TGrid.CellAt(AX, AY: Integer; out AColumn, ARow: Integer);
begin
  AColumn := AX div FColumnWidth;
  ARow := AY div FRowHeight;
end;
```
