---
rule: privileged-action-without-check
units: System.Classes
scope: project
config: {"authorization": {"checks": ["CheckRight"], "actions": ["DeleteCustomer"], "handlers": ["DeleteClick"]}}
---

# privileged-action-without-check

An action that only some users may run is reached without the check. Everybody who finds the menu item can run it. The lint configuration names the actions and the checks.

## Wrong

```pascal
type
  TAdmin = class
  public
    procedure CheckRight;
    procedure DeleteCustomer;
    procedure DeleteClick(Sender: TObject);
  end;

procedure TAdmin.CheckRight;
begin
  Writeln('right checked');
end;

procedure TAdmin.DeleteCustomer;
begin
  Writeln('deleted');
end;

procedure TAdmin.DeleteClick(Sender: TObject);
begin
  DeleteCustomer;
end;
```

## Right

```pascal
type
  TAdmin = class
  public
    procedure CheckRight;
    procedure DeleteCustomer;
    procedure DeleteClick(Sender: TObject);
  end;

procedure TAdmin.CheckRight;
begin
  Writeln('right checked');
end;

procedure TAdmin.DeleteCustomer;
begin
  Writeln('deleted');
end;

procedure TAdmin.DeleteClick(Sender: TObject);
begin
  CheckRight;
  DeleteCustomer;
end;
```
