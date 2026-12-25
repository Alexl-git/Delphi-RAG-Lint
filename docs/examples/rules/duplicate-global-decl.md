---
rule: duplicate-global-decl
scope: project
---

# duplicate-global-decl

Two units have a constant with the same name and another value. A third unit uses both and gets the one that stands last in its uses list. If the values are meant to differ, the names have to say so; if not, keep one declaration.

## Wrong

```pascal
unit Invoices;

interface

const
  Days = 7;

procedure PrintPayTime;

implementation

procedure PrintPayTime;
begin
  Writeln(Days, ' days');
end;

end.
```

```pascal
unit Offers;

interface

const
  Days = 5;

procedure PrintOfferTime;

implementation

procedure PrintOfferTime;
begin
  Writeln(Days, ' days');
end;

end.
```

## Right

```pascal
unit Invoices;

interface

const
  DaysToPay = 7;

procedure PrintPayTime;

implementation

procedure PrintPayTime;
begin
  Writeln(DaysToPay, ' days');
end;

end.
```

```pascal
unit Offers;

interface

const
  DaysValid = 5;

procedure PrintOfferTime;

implementation

procedure PrintOfferTime;
begin
  Writeln(DaysValid, ' days');
end;

end.
```
