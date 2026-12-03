unit AfUnit;

interface

procedure RunAll;

implementation

uses
  System.Classes;

procedure Sum(const pA: TArray<Integer>; pLst: TStringList);
var
  I, N: Integer;
begin
  N:= 0;
  for I:= 0 to High(pA) + 1 do
    N:= N + pA[I];
  for I:= Low(pA) to Length(pA) do
    N:= N + pA[I];
  for I:= Length(pA) downto 0 do
    N:= N + pA[I];
  for I:= pLst.Count downto 0 do
    pLst[I]:= '';
  if N < 0 then Exit;
end;

procedure RunAll;
var
  L: TStringList;
begin
  L:= TStringList.Create;
  try
    Sum(nil, L);
  finally
    L.Free;
  end;
end;

end.
