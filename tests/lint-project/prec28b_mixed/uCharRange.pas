unit uCharRange;

{ manual-inrange: InRange has no overload for a character (PREC28-B). }

interface

function Printable(AChar: Char; ANext: string): Boolean;
function InTable(AChar: Char): Boolean;
function InMonth(ADay: Integer; const AList: TArray<Integer>): Boolean;

implementation

const
  TABLE: array ['A' .. 'Z'] of Byte = (0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 0, 1, 2, 3, 4, 5);

function Printable(AChar: Char; ANext: string): Boolean;
begin
  Result:= (ANext[1] >= Char(32)) and (ANext[1] <= Char(127));
  if (AChar >= WideChar(65)) and (AChar <= WideChar(90)) then Result:= False;
end;

function InTable(AChar: Char): Boolean;
begin
  Result:= (AChar >= Low(TABLE)) and (AChar <= High(TABLE));
end;

function InMonth(ADay: Integer; const AList: TArray<Integer>): Boolean;
begin
  Result:= (ADay >= 1) and (ADay <= 31); // HIT
  if (AList[0] >= 1) and (AList[0] <= 12) then Result:= False; // HIT
end;

end.
