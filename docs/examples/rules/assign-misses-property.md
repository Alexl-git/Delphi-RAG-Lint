---
rule: assign-misses-property
units: System.Classes
scope: project
library: yes
---

# assign-misses-property

Somebody added a property and did not think of Assign. The copy looks right, and only the new value is the old one. Copy it as well. When the property must not be copied, name it in a comment inside Assign: then the rule is silent, and the next reader knows it too.

## Wrong

```pascal
type
  TPen = class(TPersistent)
  private
    FColor: Integer;
    FWidth: Integer;
    FStyle: Integer;
    FMode: Integer;
  public
    procedure Assign(Source: TPersistent); override;
    function IsInverted: Boolean;
  published
    property Color: Integer read FColor write FColor;
    property Width: Integer read FWidth write FWidth;
    property Style: Integer read FStyle write FStyle;
    property Mode: Integer read FMode write FMode;
  end;

function TPen.IsInverted: Boolean;
begin
  Result := FMode = 1;
end;

procedure TPen.Assign(Source: TPersistent);
begin
  if Source is TPen then
  begin
    FColor := TPen(Source).Color;
    FWidth := TPen(Source).Width;
    FStyle := TPen(Source).Style;
  end
  else
    inherited Assign(Source);
end;
```

## Right

```pascal
type
  TPen = class(TPersistent)
  private
    FColor: Integer;
    FWidth: Integer;
    FStyle: Integer;
    FMode: Integer;
  public
    procedure Assign(Source: TPersistent); override;
    function IsInverted: Boolean;
  published
    property Color: Integer read FColor write FColor;
    property Width: Integer read FWidth write FWidth;
    property Style: Integer read FStyle write FStyle;
    property Mode: Integer read FMode write FMode;
  end;

function TPen.IsInverted: Boolean;
begin
  Result := FMode = 1;
end;

procedure TPen.Assign(Source: TPersistent);
begin
  if Source is TPen then
  begin
    FColor := TPen(Source).Color;
    FWidth := TPen(Source).Width;
    FStyle := TPen(Source).Style;
    FMode := TPen(Source).Mode;
  end
  else
    inherited Assign(Source);
end;
```
