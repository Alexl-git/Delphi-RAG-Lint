---
rule: query-name-with-effect
scope: project
---

# query-name-with-effect

A name that starts with Is promises a question. Calling it twice should not change anything.

## Wrong

```pascal
type
  TDoor = class
  private
    FChecks: Integer;
    FOpen: Boolean;
  public
    procedure Open;
    procedure Reset;
    function IsOpen: Boolean;
  end;

procedure TDoor.Open;
begin
  FOpen := True;
end;

procedure TDoor.Reset;
begin
  FOpen := False;
  FChecks := 0;
end;

function TDoor.IsOpen: Boolean;
begin
  Inc(FChecks);
  Result := FOpen;
end;
```

## Right

```pascal
type
  TDoor = class
  private
    FOpen: Boolean;
  public
    procedure Open;
    procedure Reset;
    function IsOpen: Boolean;
  end;

procedure TDoor.Open;
begin
  FOpen := True;
end;

procedure TDoor.Reset;
begin
  FOpen := False;
end;

function TDoor.IsOpen: Boolean;
begin
  Result := FOpen;
end;
```
