// used-before-assignment: 1
unit Main;

{ Print is a routine of Types; the stranger has a class with a method Print }

interface

uses
  Types;

procedure Show;

implementation

procedure Show;
var
  Count: Integer;
begin
  Print(Count);
end;

end.
