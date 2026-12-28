unit uFarUser;

interface

uses
  uFar; // HIT unused-unit-in-uses

function Far: Integer;

implementation

function Far: Integer;
var
  Gone: Integer; // OK unused-local
begin
  Result := 1;
  {$I ..\nowhere\missing.inc}
end;

end.