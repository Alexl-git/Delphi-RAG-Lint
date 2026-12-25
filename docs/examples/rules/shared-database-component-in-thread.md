---
rule: shared-database-component-in-thread
units: System.Classes, System.SysUtils, FireDAC.Comp.Client
scope: project
also: mutable-global-variable, read-never-assigned
---

# shared-database-component-in-thread

A FireDAC connection may be used by one thread at a time. A worker that uses the connection of the data module disturbs the main thread.

## Wrong

```pascal
type
  TData = class(TDataModule)
    Query: TFDQuery;
  end;

  TCleaner = class(TThread)
  protected
    procedure Execute; override;
  end;

var
  Data: TData;

procedure TCleaner.Execute;
begin
  try
    Data.Query.ExecSQL;
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```

## Right

```pascal
type
  TCleaner = class(TThread)
  private
    FDefinition: string;
  public
    constructor Create(const ADefinition: string);
  protected
    procedure Execute; override;
  end;

constructor TCleaner.Create(const ADefinition: string);
begin
  inherited Create(True);
  FDefinition := ADefinition;
end;

procedure TCleaner.Execute;
var
  Query: TFDQuery;
begin
  try
    Query := TFDQuery.Create(nil);
    try
      Query.ConnectionName := FDefinition;
      Query.ExecSQL('DELETE FROM LOG WHERE ID < 100');
    finally
      Query.Free;
    end;
  except
    on E: Exception do
      Writeln(E.Message);
  end;
end;
```
