unit uUserA;

interface

uses
  uUtil, uLeaf;

function UseA(AValue: Integer): Integer;

implementation

function UseA(AValue: Integer): Integer;
var
  M: TMode;
begin
  M := mdOne;
  if M = mdTwo then Exit(0);
  Result := Helper(AValue) + Shared(AValue) + LeafCalc(AValue);
end;

end.