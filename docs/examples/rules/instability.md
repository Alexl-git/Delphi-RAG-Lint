---
rule: instability
no-proof: the figure needs many units that depend on each other
no-compile: the used classes are not declared
---

# instability

A class that depends on many others and that nothing depends on changes whenever one of them changes.

## Wrong

```pascal
type
  TDashboard = class
  private
    FOrders: TOrderStore;
    FUsers: TUserStore;
    FMailer: TMailer;
    FPrinter: TPrinter;
    FCharts: TChartBuilder;
  end;
```

## Right

```pascal
type
  IDashboardData = interface
    function Summary: string;
  end;

  TDashboard = class
  private
    FData: IDashboardData;
  end;
```
