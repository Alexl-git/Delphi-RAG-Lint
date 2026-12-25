---
rule: ambiguous-unit-reference
scope: project
also: duplicate-global-decl
---

# ambiguous-unit-reference

Both units declare Convert, and the last one in the uses list wins. Somebody sorts the list, everything still compiles, and the results are different. Names that say what they do cannot be mixed up; where you cannot rename, write MetricUnits.Convert.

## Wrong

```pascal
unit MetricUnits;

interface

function Convert(AValue: Double): Double;

implementation

function Convert(AValue: Double): Double;
begin
  Result := AValue * 2.54;
end;

end.
```

```pascal
unit ImperialUnits;

interface

function Convert(AValue: Double): Double;

implementation

function Convert(AValue: Double): Double;
begin
  Result := AValue / 2.54;
end;

end.
```

```pascal
unit Distances;

interface

procedure PrintDistance(AInches: Double);

implementation

uses
  MetricUnits, ImperialUnits;

procedure PrintDistance(AInches: Double);
begin
  Writeln(Convert(AInches):0:2);
end;

end.
```

## Right

```pascal
unit MetricUnits;

interface

function InchesToCentimetres(AValue: Double): Double;

implementation

function InchesToCentimetres(AValue: Double): Double;
begin
  Result := AValue * 2.54;
end;

end.
```

```pascal
unit ImperialUnits;

interface

function CentimetresToInches(AValue: Double): Double;

implementation

function CentimetresToInches(AValue: Double): Double;
begin
  Result := AValue / 2.54;
end;

end.
```

```pascal
unit Distances;

interface

procedure PrintDistance(AInches: Double);

implementation

uses
  MetricUnits;

procedure PrintDistance(AInches: Double);
begin
  Writeln(InchesToCentimetres(AInches):0:2);
end;

end.
```
