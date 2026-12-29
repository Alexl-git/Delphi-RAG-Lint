unit DeclU;
interface
uses BaseU, LibH;
type
  THold = class
    F: TA;
    R: TR;
    function Give: TA;
    property P: TA read F;
  end;
var
  V: TA; Obj: TRoot; Kid: TKid; RV: TR; Hold: THold; PV: ^TA; Plain: Pointer; Arr: array[0..1] of TA;
function Make: TA;
implementation
function THold.Give: TA; begin Result:= F end;
function Make: TA; begin Result:= V end;
initialization
  V:= TA.Create; Obj:= V; Kid:= TKid.Create; Hold:= THold.Create; Hold.F:= V; PV:= @V; Plain:= V; Arr[0]:= V;
end.
