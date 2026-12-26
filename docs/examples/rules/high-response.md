---
rule: high-response
no-proof: a class would need more than 100 methods and called routines
no-compile: the called routines are not declared
---

# high-response

The more routines a class can set off, the more paths a test has to cover and a reader has to follow.
The number is the methods of the class plus the different routine names they call, with or without parentheses
(`N := List.Total;` counts since 2.8). Reading a property is not a call.

## Wrong

```pascal
procedure TReportWindow.Refresh;
begin
  LoadData;
  SortRows;
  FilterRows;
  ComputeTotals;
  FormatCells;
  DrawChart;
  // ... more than fifty different methods and calls in one class
end;
```

## Right

```pascal
procedure TReportWindow.Refresh;
begin
  FData.Load;
  FView.Show(FData);
end;
```
