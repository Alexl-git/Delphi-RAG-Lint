---
rule: query-in-loop
units: System.Classes, FireDAC.Stan.Param, FireDAC.Comp.Client
---

# query-in-loop

One query per item means one round trip to the server per item. With many items the list takes seconds instead of milliseconds.

## Wrong

```pascal
procedure ShowNames(AQuery: TFDQuery; const AIds: array of Integer);
var
  Id: Integer;
begin
  AQuery.SQL.Text := 'SELECT name FROM customers WHERE id = :id';
  for Id in AIds do
  begin
    AQuery.Close;
    AQuery.Params[0].AsInteger := Id;
    AQuery.Open;
    Writeln(AQuery.Fields[0].AsString);
  end;
end;
```

## Right

```pascal
procedure ShowNames(AQuery: TFDQuery; ARegion: Integer);
begin
  AQuery.SQL.Text := 'SELECT name FROM customers WHERE region = :region';
  AQuery.Params[0].AsInteger := ARegion;
  AQuery.Open;
  while not AQuery.Eof do
  begin
    Writeln(AQuery.Fields[0].AsString);
    AQuery.Next;
  end;
end;
```
