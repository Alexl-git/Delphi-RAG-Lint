---
rule: sql-add-without-clear
units: FireDAC.Comp.Client, FireDAC.Stan.Param
---

# sql-add-without-clear

Add appends to the text the query already has. On the second call the statement is there twice and fails.

## Wrong

```pascal
type
  TCustomers = class
  private
    FQuery: TFDQuery;
  public
    procedure Load;
  end;

procedure TCustomers.Load;
begin
  FQuery.SQL.Add('SELECT ID FROM CUSTOMER');
  FQuery.Open;
end;
```

## Right

```pascal
type
  TCustomers = class
  private
    FQuery: TFDQuery;
  public
    procedure Load;
  end;

procedure TCustomers.Load;
begin
  FQuery.SQL.Clear;
  FQuery.SQL.Add('SELECT ID FROM CUSTOMER');
  FQuery.Open;
end;
```
