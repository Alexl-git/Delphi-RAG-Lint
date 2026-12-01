unit uExprHost;

interface

const
  V = '1.2.3';
  W = 2;

function AfterConst: Integer;

implementation

function AfterConst: Integer;
begin
  Result := V + W;
end;

end.
