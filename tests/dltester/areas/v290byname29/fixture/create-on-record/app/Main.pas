// constructor-call-on-instance: 0
unit Main;

{ TSpot is a record in Types and a class in the stranger }

interface

uses
  Types;

procedure Show;

implementation

procedure Show;
var
  Spot: TSpot;
begin
  Spot.Create(1);
  Writeln(Spot.Left);
end;

end.
