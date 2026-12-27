// reset-misses-field: 1
unit Main;

{ TCount is a number in Types and a class in the stranger }

interface

uses
  Types;

type
  TRunStatistics = class
  strict private
    FFiles: Integer;
    FBytes: Integer;
    FWarnings: Integer;
    FErrors: TCount;
  public
    procedure AddFile(ASize: Integer);
    procedure AddProblem(AIsError: Boolean);
    procedure Reset;
  end;

procedure StartNextRun(AStatistics: TRunStatistics);

implementation

procedure TRunStatistics.AddFile(ASize: Integer);
begin
  FFiles:= FFiles + 1;
  FBytes:= FBytes + ASize;
end;

procedure TRunStatistics.AddProblem(AIsError: Boolean);
begin
  if AIsError then
    FErrors:= FErrors + 1
  else
    FWarnings:= FWarnings + 1;
  Writeln(FFiles, ' ', FBytes, ' ', FWarnings, ' ', FErrors);
end;

procedure TRunStatistics.Reset;
begin
  FFiles:= 0;
  FBytes:= 0;
  FWarnings:= 0;
end;

procedure StartNextRun(AStatistics: TRunStatistics);
begin
  AStatistics.Reset;
end;

end.
