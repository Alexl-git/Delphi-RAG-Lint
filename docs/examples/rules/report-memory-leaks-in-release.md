---
rule: report-memory-leaks-in-release
---

# report-memory-leaks-in-release

The leak report is for the developer. In a released program the customer gets a box full of addresses when closing.

## Wrong

```pascal
procedure Configure;
begin
  ReportMemoryLeaksOnShutdown := True;
end;
```

## Right

```pascal
procedure Configure;
begin
  {$IFDEF DEBUG}
  ReportMemoryLeaksOnShutdown := True;
  {$ENDIF}
end;
```
