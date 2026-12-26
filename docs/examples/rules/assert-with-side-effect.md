---
rule: assert-with-side-effect
scope: project
---

# assert-with-side-effect

In the version for the customer Assert is switched off, and the call inside it is gone too. The test version counts, the delivered one never does.

## Wrong

```pascal
type
  TJournal = class
  strict private
    FCount: Integer;
  public
    function Add: Boolean;
    procedure AddLine;
    property Count: Integer read FCount;
  end;

function TJournal.Add: Boolean;
begin
  Inc(FCount);
  Result := FCount > 0;
end;

procedure TJournal.AddLine;
begin
  Assert(Add, 'The journal is full');
end;
```

## Right

```pascal
type
  TJournal = class
  strict private
    FCount: Integer;
  public
    function Add: Boolean;
    procedure AddLine;
    property Count: Integer read FCount;
  end;

function TJournal.Add: Boolean;
begin
  Inc(FCount);
  Result := FCount > 0;
end;

procedure TJournal.AddLine;
var
  Added: Boolean;
begin
  Added := Add;
  Assert(Added, 'The journal is full');
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
