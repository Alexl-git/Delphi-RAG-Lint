unit InfDupUse;

interface

uses
  InfDefs, InfDup;

procedure RunDup(O: TOuter);

implementation

procedure RunDup(O: TOuter);
begin
  var X3 := O.Inner.Dup;
  X3.Bar;
end;

end.
