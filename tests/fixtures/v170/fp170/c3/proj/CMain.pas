unit CMain;

{ FP170 C3 fixture: the only project unit; it reaches LibStr through its own uses clause. }

interface

uses
  LibStr;

function Go: Integer;

implementation

function Go: Integer;
begin
  Result:= Twice('ab');
end;

end.