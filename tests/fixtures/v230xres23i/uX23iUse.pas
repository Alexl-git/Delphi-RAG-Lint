unit uX23iUse;

interface

procedure X23iChains;

implementation

uses
  uX23iTypes;

procedure X23iChains;
var
  I: Integer;
begin
  I:= 1;
  var P1:= X23iPTbl;
  P1^[I].Bump;
  var P2:= X23iPRec;
  P2^.Bump;
  var P3:= X23iPRec;
  P3.Bump;
  var P4:= X23iGetP;
  P4^.Bump;
  var P5:= PX23iRec(X23iRaw);
  P5.Bump;
  var P6:= X23iPTbl;
  I:= P6^[2].Ac.Twice;
  var P7:= X23iGetP();
  P7.Bump;
  var C1:= PX23iRec(X23iRaw)^;
  C1.Bump;
  var C2:= X23iPTbl^[I];
  C2.Bump;
  var C3:= PX23iRec(X23iRaw);
  C3^.Bump;
  var K1:= X23iAnon^[I];
  K1.Bump;
  var C4: PX23iTbl:= X23iPTbl;
  C4^[I].Bump;
  var N1:= PX23iOther(X23iRaw);
  N1^.Bump;
  var N2:= X23iRaw;
  N2^.Bump;
  var N3:= X23iPTbl;
  N3^.Bump;
  var N4:= X23iPRec;
  N4^.Ac.Bump;
end;

end.