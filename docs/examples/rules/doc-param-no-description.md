---
rule: doc-param-no-description
scope: project
---

# doc-param-no-description

The tag looks like documentation, but it says only what the declaration says already. Is the total in cents or in euros? That is the question.

## Wrong

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ATotal"></param>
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
