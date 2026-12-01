unit uBodyHost;

interface

procedure P;
function AfterBody: Integer;

implementation

var
  X: Integer;

procedure P;
{$I Body.inc}

function AfterBody: Integer;
begin
  Result := X;
end;

end.
