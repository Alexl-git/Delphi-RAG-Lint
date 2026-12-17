unit SeesA;

interface

uses
  LibA, Maker;

procedure Run(pMaker: TMaker);

implementation

procedure Run(pMaker: TMaker);
begin
  var A := NewDoc;
  A.Add;
  var B := pMaker.Build;
  B.Add;
  var C := pMaker.Over(1);
  C.Add;
end;

end.
