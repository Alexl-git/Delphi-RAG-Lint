---
rule: property-accessor-name
---

# property-accessor-name

A getter with the usual name is found at once. Another name makes the reader search for what the property reads.

## Wrong

```pascal
type
  TItem = class
  private
    FCaption: string;
    function ReadTheCaption: string;
  public
    constructor Create(const ACaption: string);
    property Caption: string read ReadTheCaption;
  end;

constructor TItem.Create(const ACaption: string);
begin
  inherited Create;
  FCaption := ACaption;
end;

function TItem.ReadTheCaption: string;
begin
  Result := '[' + FCaption + ']';
end;
```

## Right

```pascal
type
  TItem = class
  private
    FCaption: string;
    function GetCaption: string;
  public
    constructor Create(const ACaption: string);
    property Caption: string read GetCaption;
  end;

constructor TItem.Create(const ACaption: string);
begin
  inherited Create;
  FCaption := ACaption;
end;

function TItem.GetCaption: string;
begin
  Result := '[' + FCaption + ']';
end;
```
