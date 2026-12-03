unit uUser;

interface

procedure Work;

implementation

uses
  uVals;

procedure Work;
var
  B: TBox;
begin
  B := TBox.Create;
  SetIt(B.FCount); // V1
  GetIt(B.FCount); // O1
  SetIt(GVal); // V2
  GetIt(uVals.GVal); // O2
  ByVal(B.FCount); // C1
  Inc(B.FCount); // I1
  B.Free;
end;

end.
