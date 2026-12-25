---
rule: doc-orphan-block
---

# doc-orphan-block

Two blocks of facts stand above one routine. The first belongs to a routine that was deleted or moved, but the reader takes its facts for true. Delete the first one.

## Wrong

```pascal
unit Totals;

interface

/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// Called from: Offers.PrintOffer (Offers.pas)
/// <!-- drag-lint:auto END -->
/// </remarks>

/// <summary>Prints the total of an order.</summary>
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
