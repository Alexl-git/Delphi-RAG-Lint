unit uMinMaxResult;

interface

function Capped(ARow, APage: Integer): Integer;
function Longest(const AText, AOther: string): string;
function OuterCapped(ARow, APage: Integer): Integer;
function Lowest(ARow, APage: Integer): Integer;

implementation

function Capped(ARow, APage: Integer): Integer;
begin
  Result:= ARow;
  if Result > APage then Result:= APage; // HIT
end;

function Longest(const AText, AOther: string): string;
begin
  Result:= AText;
  if AOther > Result then Result:= AOther;
end;

function OuterCapped(ARow, APage: Integer): Integer;

  procedure Cap;
  begin
    if Result > APage then Result:= APage; // HIT
  end;

begin
  Result:= ARow;
  Cap;
end;

function Lowest(ARow, APage: Integer): Integer;
begin
  if ARow < APage then Result:= ARow // HIT
  else Result:= APage;
end;

end.