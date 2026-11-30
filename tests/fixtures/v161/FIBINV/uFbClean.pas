unit uFbClean;

{ FIBINV fixture: negative control, no FIB dollar text anywhere. }

interface

function CleanSql: string;

implementation

function CleanSql: string;
begin
  Result := 'SELECT ID FROM ORDERS';
end;

end.