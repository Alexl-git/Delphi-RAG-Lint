---
rule: local-hides-unit-level-name
scope: project
---

# local-hides-unit-level-name

The local Margin hides the constant. The author meant the constant of the unit in the last line; the compiler takes the local one, and the text stands in the wrong place.

## Wrong

```pascal
unit PageLayout;

interface

const
  Margin = 20;

function TextWidth(APageWidth: Integer; AWide: Boolean): Integer;

implementation

function TextWidth(APageWidth: Integer; AWide: Boolean): Integer;
var
  Margin: Integer;
begin
  Margin := if AWide then 5 else 10;
  Result := APageWidth - 2 * Margin;
end;

end.
```

## Right

```pascal
unit PageLayout;

interface

const
  Margin = 20;

function TextWidth(APageWidth: Integer; AWide: Boolean): Integer;

implementation

function TextWidth(APageWidth: Integer; AWide: Boolean): Integer;
var
  Indent: Integer;
begin
  Indent := if AWide then 5 else 10;
  Result := APageWidth - 2 * (Margin + Indent);
end;

end.
```

## Delphi 5

The if expression came with Delphi 13. Before it, write `if AWide then Indent := 5 else Indent := 10;`.
