unit uX23eUse;

interface

procedure X23eChains;

implementation

uses
  uX23eTypes;

procedure X23eChains;
var
  H: TX23eNode;
  I: Integer;
begin
  H:= X23eMake;
  I:= 1;
  X23eTbl^[I].Bump;
  X23ePTbl^[I].Bump;
  with H do Find('c').Touch;
  with H do Pick(1, 2).Touch;
  X23eMake().Find('b').Touch;
  var V1:= X23eTbl^[I];
  V1.Bump;
  var V2:= X23eTbl^[2].Ac;
  I:= V2.Twice;
  var V3:= 'abc';
  I:= V3.Len;
  var V4:= 22;
  I:= V4.Twice;
  var V5:= 'a';
  I:= V5.Len;
  var V6:= 3000000000;
  I:= V6.Twice;
  with H do Missing('d').Touch;
end;

end.