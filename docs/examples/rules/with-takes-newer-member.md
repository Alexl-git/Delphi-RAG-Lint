---
rule: with-takes-newer-member
scope: project
also: with-statement
---

# with-takes-newer-member

Up to Delphi XE, TRect had only edges and corners, so Width in this block was the width of the panel. Since Delphi XE2 TRect has a Width of its own, and the same line reads that one. Nothing warns about it, and the text is drawn at the wrong place.

## Wrong

```pascal
type
  TRect = record
    Left, Top, Right, Bottom: Integer;
    function Width: Integer;
  end;

  TPanel = class
  private
    FWidth: Integer;
  public
    procedure Shift(var ABounds: TRect);
    property Width: Integer read FWidth write FWidth;
  end;

function TRect.Width: Integer;
begin
  Result := Right - Left;
end;

procedure TPanel.Shift(var ABounds: TRect);
begin
  with ABounds do
    Right := Width;
end;
```

## Right

```pascal
type
  TRect = record
    Left, Top, Right, Bottom: Integer;
    function Width: Integer;
  end;

  TPanel = class
  private
    FWidth: Integer;
  public
    procedure Shift(var ABounds: TRect);
    property Width: Integer read FWidth write FWidth;
  end;

function TRect.Width: Integer;
begin
  Result := Right - Left;
end;

procedure TPanel.Shift(var ABounds: TRect);
begin
  ABounds.Right := Width;
end;
```
