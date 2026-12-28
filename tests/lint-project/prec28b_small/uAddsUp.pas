unit uAddsUp;

interface

type
  TLine = record
    Name: string;
    Total: Integer;
    procedure GrowBy(pBy: Integer);
  end;

function Names(const pLines: TArray<TLine>): string;
procedure AddOne(var pLines: TArray<TLine>);
procedure FillAll(var pLines: TArray<TLine>);
procedure RaiseAll(var pLines: TArray<TLine>);

implementation

procedure TLine.GrowBy(pBy: Integer);
begin
  Total:= Total + pBy;
end;

procedure FillLine(var pLine: TLine);
begin
  pLine.Total:= 1;
end;

{ only read: for-in says the same }
function Names(const pLines: TArray<TLine>): string;
begin
  Result:= '';
  for var I:= 0 to High(pLines) do // HIT
    Result:= Result + pLines[I].Name;
end;

{ the element changes inside Inc: the variable of a for-in loop would be a copy }
procedure AddOne(var pLines: TArray<TLine>);
begin
  for var I:= 0 to High(pLines) do
    if pLines[I].Name <> '' then
      Inc(pLines[I].Total);
end;

{ the element goes to a var parameter }
procedure FillAll(var pLines: TArray<TLine>);
begin
  for var I:= 0 to High(pLines) do
    FillLine(pLines[I]);
end;

{ the method changes the record in the array; on the copy of a for-in loop the change would be lost }
procedure RaiseAll(var pLines: TArray<TLine>);
begin
  for var I:= 0 to High(pLines) do
    pLines[I].GrowBy(2);
end;

end.
