unit Mov6;

interface

function Val6: Integer;

implementation

uses
  RunAfter1 {$IFDEF NEVERSET}, RunDeep6 {$ENDIF};

function Val6: Integer;
begin
  Result:= 6;
end;

end.
