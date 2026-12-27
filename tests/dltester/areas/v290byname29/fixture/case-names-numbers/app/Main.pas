// case-magic-numbers: 0
unit Main;

{ Red, Green and Blue are constants in Types and routines in the stranger }

interface

uses
  Types;

function ColorOf(AKind: Integer): Integer;

implementation

function ColorOf(AKind: Integer): Integer;
begin
  case AKind of
    7: Result:= Red;
    8: Result:= Green;
    9: Result:= Blue;
  else
    Result:= 0;
  end;
end;

end.
