---
rule: circular-uses
scope: project
also: cycle-participant-unit
---

# circular-uses

Each unit needs the other one, so neither can be used, tested or understood alone. What needs both belongs into a third unit.

## Wrong

```pascal
unit Customers;

interface

function CustomerName: string;
procedure PrintCustomer;

implementation

uses
  Orders;

function CustomerName: string;
begin
  Result := 'Anna';
end;

procedure PrintCustomer;
begin
  Writeln(CustomerName, OrderCount);
end;

end.
```

```pascal
unit Orders;

interface

function OrderCount: Integer;
procedure PrintOrders;

implementation

uses
  Customers;

function OrderCount: Integer;
begin
  Result := 3;
end;

procedure PrintOrders;
begin
  Writeln(OrderCount, CustomerName);
end;

end.
```

## Right

```pascal
unit Customers;

interface

function CustomerName: string;

implementation

function CustomerName: string;
begin
  Result := 'Anna';
end;

end.
```

```pascal
unit Orders;

interface

function OrderCount: Integer;

implementation

function OrderCount: Integer;
begin
  Result := 3;
end;

end.
```

```pascal
unit Reports;

interface

procedure PrintCustomer;
procedure PrintOrders;

implementation

uses
  Customers, Orders;

procedure PrintCustomer;
begin
  Writeln(CustomerName, OrderCount);
end;

procedure PrintOrders;
begin
  Writeln(OrderCount, CustomerName);
end;

end.
```
