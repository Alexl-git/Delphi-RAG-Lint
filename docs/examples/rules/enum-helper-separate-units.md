---
rule: enum-helper-separate-units
scope: project
---

# enum-helper-separate-units

Who uses only the unit with the type does not see the helper, and writes the same texts once more. Keep both in one unit.

## Wrong

```pascal
unit OrderStates;

interface

type
  TOrderState = (osOpen, osPaid);

implementation

end.
```

```pascal
unit OrderStateTexts;

interface

uses
  OrderStates;

type
  TOrderStateHelper = record helper for TOrderState
    function Text: string;
  end;

implementation

function TOrderStateHelper.Text: string;
begin
  case Self of
    osOpen: Result := 'open';
    osPaid: Result := 'paid';
  end;
end;

end.
```

## Right

```pascal
unit OrderStates;

interface

type
  TOrderState = (osOpen, osPaid);

  TOrderStateHelper = record helper for TOrderState
    function Text: string;
  end;

implementation

function TOrderStateHelper.Text: string;
begin
  case Self of
    osOpen: Result := 'open';
    osPaid: Result := 'paid';
  end;
end;

end.
```

## Delphi 5

Helpers for simple types came with Delphi XE3. In older versions write a function in the unit of the type.
