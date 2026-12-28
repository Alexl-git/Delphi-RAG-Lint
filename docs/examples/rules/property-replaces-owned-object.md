---
rule: property-replaces-owned-object
units: System.Classes
scope: project
library: yes
---

# property-replaces-owned-object

One line, Report.Lines := Memo.Lines, and two things go wrong. The list that the report created is never freed, and at the end the report frees the lines of the memo. The crash comes later and in another place. Give the property a setter that copies the content with Assign.

## Wrong

```pascal
type
  TReport = class
  private
    FLines: TStringList;
  public
    constructor Create;
    destructor Destroy; override;
    property Lines: TStringList read FLines write FLines;
  end;

constructor TReport.Create;
begin
  inherited Create;
  FLines := TStringList.Create;
end;

destructor TReport.Destroy;
begin
  FLines.Free;
  inherited Destroy;
end;
```

## Right

```pascal
type
  TReport = class
  private
    FLines: TStringList;
    procedure SetLines(const Value: TStringList);
  public
    constructor Create;
    destructor Destroy; override;
    property Lines: TStringList read FLines write SetLines;
  end;

constructor TReport.Create;
begin
  inherited Create;
  FLines := TStringList.Create;
end;

destructor TReport.Destroy;
begin
  FLines.Free;
  inherited Destroy;
end;

procedure TReport.SetLines(const Value: TStringList);
begin
  FLines.Assign(Value);
end;
```
