unit OneLine;
interface
type
  TA = class
  private
    FX: Integer;
  public
    function GetX: Integer;
    procedure SetX(V: Integer);
    procedure Two;
  end;
function F1: Integer;
implementation
var G: Integer;
function F1: Integer; begin Result:= G; end;
procedure Loc1; begin G:= 1; end; procedure Loc2; begin G:= 2; end;
function TA.GetX: Integer; begin Result:= FX; end;
procedure TA.SetX(V: Integer); begin FX:= V; end;
procedure TA.Two;
begin
  FX:= 3;
end;
end.
