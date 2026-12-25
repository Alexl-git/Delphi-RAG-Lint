---
rule: dataset-open-without-close
units: System.Classes, FireDAC.Comp.Client
---

# dataset-open-without-close

The query stays open after the work is done, with its cursor on the server and all rows in memory. When First raises, nobody closes it either.

## Wrong

```pascal
function FirstName(AModule: TComponent): string;
var
  Query: TFDQuery;
begin
  Query := AModule.FindComponent('NameQuery') as TFDQuery;
  Query.Open;
  Query.First;
  Result := Query.Fields[0].AsString;
end;
```

## Right

```pascal
function FirstName(AModule: TComponent): string;
var
  Query: TFDQuery;
begin
  Query := AModule.FindComponent('NameQuery') as TFDQuery;
  Query.Open;
  try
    Query.First;
    Result := Query.Fields[0].AsString;
  finally
    Query.Close;
  end;
end;
```
