unit ISet;

interface

type
  TFlags = set of (flOne, flTwo = 5, flThree);
  TPlain = (plOne, plTwo);
  TPlainSet = set of TPlain;
  TArr = array [(arOne, arTwo)] of Integer;
  THost = class
  public type
    TIn = set of (inOne, inTwo);
  public
    FMode: (moOne, moTwo);
    FOpts: set of (opOne, opTwo);
    procedure Go(AFlags: TFlags);
  end;

var
  GMode: (gmOne, gmTwo);
  GOpts: set of (goOne, goTwo);

implementation

procedure THost.Go(AFlags: TFlags);
type
  TLoc = set of (loOne, loTwo);
var
  L: TLoc;
  M: (vaOne, vaTwo);
  O: set of (vsOne, vsTwo);
begin
  L:= [loTwo];
  M:= vaTwo;
  O:= [vsOne];
  FMode:= moTwo;
  FOpts:= [opOne];
  GMode:= gmTwo;
  GOpts:= [goTwo];
  if flTwo in AFlags then Include(AFlags, flThree);
  var X: TIn:= [inTwo];
  var A: TArr;
  A[arTwo]:= Ord(flTwo) + Ord(flThree);
  WriteLn(Ord(vaTwo), Ord(loTwo), A[arTwo], L = [], M = vaOne, O = [], X = [], Ord(ISet.flTwo));
end;

end.