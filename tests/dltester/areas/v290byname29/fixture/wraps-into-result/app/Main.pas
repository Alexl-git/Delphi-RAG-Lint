// raw-memory-leak: 1
unit Main;

{ BlockSize only reads the block; a stranger has a function of that name that returns an object. }

interface

function Measure(pCount: Integer): Integer;

implementation

function BlockSize(pBlock: Pointer): Integer;
begin
  Result:= PInteger(pBlock)^;
end;

function Measure(pCount: Integer): Integer;
var
  P: Pointer;
begin
  GetMem(P, pCount);
  Result:= BlockSize(P);
end;

end.
