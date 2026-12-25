---
rule: raise-in-hash-or-tostring
units: System.SysUtils
---

# raise-in-hash-or-tostring

Lists, dictionaries and the debugger call these methods where nobody expects an exception.

## Wrong

```pascal
type
  TCustomer = class
  private
    FName: string;
  public
    constructor Create(const AName: string);
    function ToString: string; override;
  end;

constructor TCustomer.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
end;

function TCustomer.ToString: string;
begin
  if FName = '' then
    raise EInvalidOpException.Create('No name');
  Result := FName;
end;
```

## Right

```pascal
type
  TCustomer = class
  private
    FName: string;
  public
    constructor Create(const AName: string);
    function ToString: string; override;
  end;

constructor TCustomer.Create(const AName: string);
begin
  inherited Create;
  FName := AName;
end;

function TCustomer.ToString: string;
begin
  Result := FName;
  if Result = '' then
    Result := '(unnamed)';
end;
```
