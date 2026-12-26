unit uZeroConst;

{ PREC28-B: found when 20 findings of the rule were read again over all code bases. }

interface

uses
  System.Types;

var
  NullPoint: TPoint;
  LastPoint: TPoint;  // HIT

function Distance(const P: TPoint): Integer;

implementation

function Distance(const P: TPoint): Integer;
begin
  Result := P.X - NullPoint.X + LastPoint.X;
end;

end.
