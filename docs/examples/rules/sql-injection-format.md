---
rule: sql-injection-format
units: FireDAC.Comp.Client, FireDAC.Stan.Param, Data.DB, System.SysUtils
---

# sql-injection-format

Format with %s puts the value into the statement text as it is. Crafted input changes what the statement does.

## Wrong

```pascal
procedure FindCustomer(AQuery: TFDQuery; const AName: string);
begin
  AQuery.SQL.Text := Format('SELECT ID FROM CUSTOMER WHERE NAME = ''%s''', [AName]);
  AQuery.Open;
end;
```

## Right

```pascal
procedure FindCustomer(AQuery: TFDQuery; const AName: string);
begin
  AQuery.SQL.Text := 'SELECT ID FROM CUSTOMER WHERE NAME = :NAME';
  AQuery.ParamByName('NAME').AsString := AName;
  AQuery.Open;
end;
```
