// maybe-used-before-assignment: 0
unit Main;

{ TBag holds arrays only in Types and a number in the stranger }

interface

uses
  Types;

procedure Show;

implementation

procedure Show;
var
  Bag: TBag;
begin
  Print(Bag);
end;

end.
