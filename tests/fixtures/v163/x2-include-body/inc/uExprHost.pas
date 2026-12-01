unit uExprHost;

interface

const
  V = {$I Ver.inc};
  W = 2;

function AfterConst: Integer;

implementation

function AfterConst: Integer;
begin
  Result := V + W;
end;

end.
