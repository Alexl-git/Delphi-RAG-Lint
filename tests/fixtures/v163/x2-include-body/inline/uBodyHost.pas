unit uBodyHost;

interface

procedure P;
function AfterBody: Integer;

implementation

var
  X: Integer;

procedure P;
begin X := 1; end;

function AfterBody: Integer;
begin
  Result := X;
end;

end.
