---
rule: doc-param-not-in-signature
scope: project
also: doc-drift
---

# doc-param-not-in-signature

The parameter was renamed, the comment was not. The tool tip in the editor shows a parameter that does not exist, and the real one has no description.

## Wrong

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ASum">The total in cents.</param>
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
