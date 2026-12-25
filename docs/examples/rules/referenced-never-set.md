---
rule: referenced-never-set
---

# referenced-never-set

A private field that is read but never assigned always has its empty value. Often the assignment was forgotten in the constructor.

## Wrong

```pascal
type
  TGreeter = class
  private
    FGreeting: string;
  public
    function Greet(const AName: string): string;
  end;

function TGreeter.Greet(const AName: string): string;
begin
  Result := FGreeting + ' ' + AName;
end;
```

## Right

```pascal
type
  TGreeter = class
  private
    FGreeting: string;
  public
    constructor Create(const AGreeting: string);
    function Greet(const AName: string): string;
  end;

constructor TGreeter.Create(const AGreeting: string);
begin
  inherited Create;
  FGreeting := AGreeting;
end;

function TGreeter.Greet(const AName: string): string;
begin
  Result := FGreeting + ' ' + AName;
end;
```
