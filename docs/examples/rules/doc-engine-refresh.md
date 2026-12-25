---
rule: doc-engine-refresh
scope: project
---

# doc-engine-refresh

drag-lint wrote the facts block itself, and the code has changed since. The reader sees a caller that is gone. `drag-lint document --apply` writes the block again; do not edit it by hand.

## Wrong

```pascal
unit Totals;

interface

/// <summary>Prints the total of an order.</summary>
/// <param name="ATotal">The total in cents.</param>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// Called from: Invoices.PrintInvoice (Invoices.pas)
/// <!-- drag-lint:auto END -->
/// </remarks>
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
