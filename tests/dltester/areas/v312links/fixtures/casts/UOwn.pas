unit UOwn;
interface
uses BaseU, DeclU, LibH;
type
  TOwnA = class helper for TA
    procedure Who;
  end;
  TOwnR = record helper for TR
    procedure Who;
  end;
procedure Go;
implementation
procedure TOwnA.Who; begin Writeln('UOwn.TOwnA') end;
procedure TOwnR.Who; begin Writeln('UOwn.TOwnR') end;
procedure Go;
var
  Loc: TA; LObj: TRoot; LR: TR;
begin
  Loc:= V; LObj:= V;
  V.Who;
  DeclU.V.Who;
  (V).Who;
  TA(V).Who;
  TA((V)).Who;
  TA(TA(V)).Who;
  TA(DeclU.V).Who;
  BaseU.TA(V).Who;
  TA(Loc).Who;
  TA(Obj).Who;
  TA(LObj).Who;
  TA(Kid).Who;
  TKid(V).Who;
  TA(Plain).Who;
  TA(Hold.F).Who;
  TA(Hold.P).Who;
  TA(Hold.Give).Who;
  TA(Make).Who;
  TA(PV^).Who;
  PV^.Who;
  Arr[0].Who;
  TA(Arr[0]).Who;
  (V as TA).Who;
  (Obj as TA).Who;
  (Kid as TA).Who;
  TR(RV).Who;
  TR(LR).Who;
  TR(Hold.R).Who;
  with TA(V) do Who;
  with V do Who;
  with TA(Obj) do Who;
end;
end.
