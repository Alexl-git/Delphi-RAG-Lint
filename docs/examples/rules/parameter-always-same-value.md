---
rule: parameter-always-same-value
scope: project
library: yes
---

# parameter-always-same-value

Every call gives False for ADraft, so the branch for drafts never runs. A reader still has to understand it, and each new call has to give a value.

## Wrong

```pascal
unit Reports;

interface

procedure PrintDay;

implementation

procedure PrintPage(const ATitle: string; ADraft: Boolean);
begin
  if ADraft then Writeln('DRAFT');
  Writeln(ATitle);
end;

procedure PrintDay;
begin
  PrintPage('Orders', False);
  PrintPage('Payments', False);
  PrintPage('Returns', False);
end;

end.
```

## Right

```pascal
unit Reports;

interface

procedure PrintDay;

implementation

procedure PrintPage(const ATitle: string);
begin
  Writeln(ATitle);
end;

procedure PrintDay;
begin
  PrintPage('Orders');
  PrintPage('Payments');
  PrintPage('Returns');
end;

end.
```
