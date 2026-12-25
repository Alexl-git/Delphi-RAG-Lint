---
rule: doc-drift
scope: project
---

# doc-drift

The comment promises a result that the routine does not have. A wrong comment is worse than none: the reader believes it and looks for his error elsewhere.

## Wrong

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ATotal">The total in cents.</param>
/// <returns>True when the total was printed.</returns>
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
