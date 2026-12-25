---
rule: reset-misses-field
scope: project
---

# reset-misses-field

The object is used again after Reset. It still holds the error count of the last run.

## Wrong

```pascal
type
  TRunStatistics = class
  strict private
    FFiles: Integer;
    FBytes: Int64;
    FWarnings: Integer;
    FErrors: Integer;
  public
    procedure AddFile(ASize: Int64);
    procedure AddProblem(AIsError: Boolean);
    procedure Reset;
  end;

procedure TRunStatistics.AddFile(ASize: Int64);
begin
  FFiles := FFiles + 1;
  FBytes := FBytes + ASize;
end;

procedure TRunStatistics.AddProblem(AIsError: Boolean);
begin
  if AIsError then
    FErrors := FErrors + 1
  else
    FWarnings := FWarnings + 1;
  Writeln(FFiles, ' ', FBytes, ' ', FWarnings, ' ', FErrors);
end;

procedure TRunStatistics.Reset;
begin
  FFiles := 0;
  FBytes := 0;
  FWarnings := 0;
end;

procedure StartNextRun(AStatistics: TRunStatistics);
begin
  AStatistics.Reset;
end;
```

## Right

```pascal
type
  TRunStatistics = class
  strict private
    FFiles: Integer;
    FBytes: Int64;
    FWarnings: Integer;
    FErrors: Integer;
  public
    procedure AddFile(ASize: Int64);
    procedure AddProblem(AIsError: Boolean);
    procedure Reset;
  end;

procedure TRunStatistics.AddFile(ASize: Int64);
begin
  FFiles := FFiles + 1;
  FBytes := FBytes + ASize;
end;

procedure TRunStatistics.AddProblem(AIsError: Boolean);
begin
  if AIsError then
    FErrors := FErrors + 1
  else
    FWarnings := FWarnings + 1;
  Writeln(FFiles, ' ', FBytes, ' ', FWarnings, ' ', FErrors);
end;

procedure TRunStatistics.Reset;
begin
  FFiles := 0;
  FBytes := 0;
  FWarnings := 0;
  FErrors := 0;
end;

procedure StartNextRun(AStatistics: TRunStatistics);
begin
  AStatistics.Reset;
end;
```

## Delphi 5

`strict private` came with Delphi 2005. In older versions write `private`.
