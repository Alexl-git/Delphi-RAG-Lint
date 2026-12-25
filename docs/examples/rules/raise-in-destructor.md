---
rule: raise-in-destructor
units: System.SysUtils
---

# raise-in-destructor

The rest of the destructor is skipped and the object is half freed. A second exception can also replace the one that is being handled.

## Wrong

```pascal
type
  TSession = class
  private
    FOpen: Boolean;
  public
    procedure Open;
    destructor Destroy; override;
  end;

procedure TSession.Open;
begin
  FOpen := True;
end;

destructor TSession.Destroy;
begin
  if FOpen then
    raise EInvalidOpException.Create('Session still open');
  inherited;
end;
```

## Right

```pascal
type
  TSession = class
  private
    FOpen: Boolean;
  public
    procedure Open;
    procedure Close;
    destructor Destroy; override;
  end;

procedure TSession.Close;
begin
  FOpen := False;
end;

procedure TSession.Open;
begin
  FOpen := True;
end;

destructor TSession.Destroy;
begin
  if FOpen then
    Close;
  inherited;
end;
```
