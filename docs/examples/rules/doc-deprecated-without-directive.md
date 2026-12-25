---
rule: doc-deprecated-without-directive
---

# doc-deprecated-without-directive

Only people who read the comment know that the routine is old. With the directive the compiler tells everybody who still calls it, and names the new one.

## Wrong

```pascal
unit Totals;

interface

/// <summary>Deprecated: use PrintTotal.</summary>
/// <param name="ATotal">The total in cents.</param>
procedure PrintSum(ATotal: Integer);

implementation

procedure PrintSum(ATotal: Integer);
begin
  Writeln('Sum: ', ATotal);
end;

end.
```

## Right

```pascal
unit Totals;

interface

/// <summary>Deprecated: use PrintTotal.</summary>
/// <param name="ATotal">The total in cents.</param>
procedure PrintSum(ATotal: Integer); deprecated 'use PrintTotal';

implementation

procedure PrintSum(ATotal: Integer);
begin
  Writeln('Sum: ', ATotal);
end;

end.
```

## Delphi 5

The directive `deprecated` came with Delphi 6, the text after it with Delphi 2009.
