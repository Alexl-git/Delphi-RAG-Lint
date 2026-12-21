unit MvApp;

interface

function RunApp: Integer;

implementation

uses
  MvLib;

function RunApp: Integer;
begin
  Result := Twice(3) + Keep(0);
end;

end.
