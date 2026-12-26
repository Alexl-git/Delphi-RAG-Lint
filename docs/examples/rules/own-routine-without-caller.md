---
rule: own-routine-without-caller
no-proof: the rule looks only at units in a folder named Services, and an example has no folders
---

# own-routine-without-caller

A sample of a rule of your own (a query on the index). Nothing calls `OldPrice` any more, but everybody who changes the prices still reads and repairs it. Put the folder of your units into the query.

## Wrong

```pascal
unit PriceService;

interface

function NetPrice(APrice: Integer): Integer;
function OldPrice(APrice: Integer): Integer;
function GrossPrice(APrice: Integer): Integer;

implementation

function NetPrice(APrice: Integer): Integer;
begin
  Result := APrice - APrice div 10;
end;

function OldPrice(APrice: Integer): Integer;
begin
  Result := APrice - APrice div 20;
end;

function GrossPrice(APrice: Integer): Integer;
begin
  Result := NetPrice(APrice) * 6 div 5;
end;

end.
```

## Right

```pascal
unit PriceService;

interface

function GrossPrice(APrice: Integer): Integer;

implementation

function NetPrice(APrice: Integer): Integer;
begin
  Result := APrice - APrice div 10;
end;

function GrossPrice(APrice: Integer): Integer;
begin
  Result := NetPrice(APrice) * 6 div 5;
end;

end.
```