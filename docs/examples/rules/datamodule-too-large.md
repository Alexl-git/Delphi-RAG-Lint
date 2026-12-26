---
rule: datamodule-too-large
scope: project
config: {"thresholds": {"datamodule-too-large": 3}}
---

# datamodule-too-large

One data module for the whole program: every window opens it, every change touches it, and two developers cannot work on it at the same time. One module for each part of the business stays small. The default limit is 25 datasets; the example sets it to 3.

## Wrong

```pascal Main.Data.pas
unit Main.Data;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient;

type
  TMainModule = class(TDataModule)
    Customers: TClientDataSet;
    Orders: TClientDataSet;
    Employees: TClientDataSet;
    Holidays: TClientDataSet;
  public
    procedure OpenAll;
  end;

implementation

{$R *.dfm}

procedure TMainModule.OpenAll;
begin
  Customers.Open;
  Orders.Open;
  Employees.Open;
  Holidays.Open;
end;

end.
```

```dfm Main.Data.dfm
object MainModule: TMainModule
  object Customers: TClientDataSet
  end
  object Orders: TClientDataSet
  end
  object Employees: TClientDataSet
  end
  object Holidays: TClientDataSet
  end
end
```

## Right

```pascal Sales.Data.pas
unit Sales.Data;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient;

type
  TSalesModule = class(TDataModule)
    Customers: TClientDataSet;
    Orders: TClientDataSet;
  public
    procedure OpenAll;
  end;

implementation

{$R *.dfm}

procedure TSalesModule.OpenAll;
begin
  Customers.Open;
  Orders.Open;
end;

end.
```

```dfm Sales.Data.dfm
object SalesModule: TSalesModule
  object Customers: TClientDataSet
  end
  object Orders: TClientDataSet
  end
end
```

```pascal Staff.Data.pas
unit Staff.Data;

interface

uses
  System.Classes, Data.DB, Datasnap.DBClient;

type
  TStaffModule = class(TDataModule)
    Employees: TClientDataSet;
    Holidays: TClientDataSet;
  public
    procedure OpenAll;
  end;

implementation

{$R *.dfm}

procedure TStaffModule.OpenAll;
begin
  Employees.Open;
  Holidays.Open;
end;

end.
```

```dfm Staff.Data.dfm
object StaffModule: TStaffModule
  object Employees: TClientDataSet
  end
  object Holidays: TClientDataSet
  end
end
```
