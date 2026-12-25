---
rule: side-effect-in-short-circuit
scope: project
---

# side-effect-in-short-circuit

The second call is skipped when the first one already decides the result, so its effect happens only sometimes.

## Wrong

```pascal
type
  TForm = class
  private
    FSaved: Integer;
  public
    function Save: Boolean;
    function SaveBoth(AFirst: Boolean): Boolean;
  end;

function TForm.Save: Boolean;
begin
  Inc(FSaved);
  Result := True;
end;

function TForm.SaveBoth(AFirst: Boolean): Boolean;
begin
  Result := AFirst or Save;
end;
```

## Right

```pascal
type
  TForm = class
  private
    FSaved: Integer;
  public
    function Save: Boolean;
    function SaveBoth(AFirst: Boolean): Boolean;
  end;

function TForm.Save: Boolean;
begin
  Inc(FSaved);
  Result := True;
end;

function TForm.SaveBoth(AFirst: Boolean): Boolean;
var
  Saved: Boolean;
begin
  Saved := Save;
  Result := AFirst or Saved;
end;
```
