unit uNesting;

interface

procedure Five(const pRows: TArray<TArray<Integer>>; pLimit: Integer);
procedure Flat(const pRows: TArray<TArray<Integer>>; pLimit: Integer);

implementation

procedure Five(const pRows: TArray<TArray<Integer>>; pLimit: Integer); // HIT
var
  Row: TArray<Integer>;
  Cell: Integer;
begin
  for Row in pRows do
    for Cell in Row do
      if Cell > 0 then
        while pLimit > Cell do
          if Odd(pLimit) then
            repeat
              Dec(pLimit);
            until pLimit < 2;
end;

procedure Flat(const pRows: TArray<TArray<Integer>>; pLimit: Integer);
var
  Row: TArray<Integer>;
  Cell: Integer;
begin
  for Row in pRows do
    for Cell in Row do
      if Cell > pLimit then
        Writeln(Cell);
end;

end.
