---
rule: field-ownership-unclear
units: System.Classes
---

# field-ownership-unclear

Who frees the list? The class does not, and the caller cannot know that he should. Either the class owns it and frees it, or the name says that the caller gets a new object.

## Wrong

```pascal
type
  TReport = class
  strict private
    FLines: TStringList;
  public
    constructor Create;
    function Lines: TStringList;
  end;

constructor TReport.Create;
begin
  inherited;
  FLines := TStringList.Create;
end;

function TReport.Lines: TStringList;
begin
  Result := FLines;
end;
```

## Right

```pascal
type
  TReport = class
  strict private
    FLines: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    function Lines: TStrings;
  end;

constructor TReport.Create;
begin
  inherited;
  FLines := TStringList.Create;
end;

destructor TReport.Destroy;
begin
  FLines.Free;
  inherited;
end;

function TReport.Lines: TStrings;
begin
  Result := FLines;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
