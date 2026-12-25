---
rule: doc-malformed-summary
scope: project
---

# doc-malformed-summary

The tool tip shows the declaration already. The comment repeats it and does not say what the routine is for.

## Wrong

```pascal
unit Totals;

interface

/// <summary>procedure PrintTotal(ATotal: Integer);</summary>
/// <param name="ATotal">The total in cents.</param>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```

## Right

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ATotal">The total in cents.</param>
procedure PrintTotal(ATotal: Integer);

implementation

procedure PrintTotal(ATotal: Integer);
begin
  Writeln('Total: ', ATotal);
end;

end.
```
