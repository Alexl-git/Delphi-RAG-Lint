unit uRc;
// lane fixture: a marked line ends in `//@ <group> <want>`: every X / Count reference of the line binds <want>, - = unbound
interface
type
  TPt = record
    X: Integer;
    Y: Integer;
  end;
  TOth = record
    X: Integer;
  end;
  TGen<T> = record
    Val: T;
    Arr: array[0..1] of T;
    Plain: TPt;
  end;
  TPair2<K, V> = record
    A: K;
    B: V;
  end;
  TNest<T> = record
    Inner: TGen<T>;
  end;
  TSwap<A1, B1> = record
    Back: TPair2<B1, A1>;
  end;
  TA = class
    Count: Integer;
    Pt: TPt;
    function Mk: TA;
    function Mk2(I: Integer): TA;
  end;
const
  CPlain: TPt = (
    X: 1; //@ control uRc.TPt.X
    Y: 2);
  CG: TGen<TPt> = (
    Val: (X: 1; //@ recgen uRc.TPt.X
          Y: 2);
    Arr: ((X: 3; //@ recgen uRc.TPt.X
           Y: 4),
          (X: 5; //@ recgen uRc.TPt.X
           Y: 6));
    Plain: (X: 7; //@ control uRc.TPt.X
            Y: 8));
  CP: TPair2<TPt, TOth> = (
    A: (X: 1; //@ recgen uRc.TPt.X
        Y: 2);
    B: (X: 3)); //@ recgen uRc.TOth.X
  CN: TNest<TPt> = (
    Inner: (Val: (X: 1; //@ recgen uRc.TPt.X
                  Y: 2)));
  CS: TSwap<TPt, TOth> = (
    Back: (A: (X: 1); //@ recgen uRc.TOth.X
           B: (X: 2; //@ recgen uRc.TPt.X
               Y: 3)));
  CGA: array[0..1] of TGen<TPt> = (
    (Val: (X: 1; //@ recgen uRc.TPt.X
           Y: 2)),
    (Val: (X: 1; //@ recgen uRc.TPt.X
           Y: 2)));
  CGM: TGen<TMissing> = (
    Val: (X: 1)); //@ empty -
  CA: record X: Integer; P: TPt; end = (
    X: 1; //@ recanon uRc.CA.X
    P: (X: 2; //@ recanon uRc.TPt.X
        Y: 3));
  CB: record X: Integer; end = (
    X: 1); //@ recanon uRc.CB.X
var
  VA: record X: Integer; end = (
    X: 4); //@ recanon uRc.VA.X
function MakeA: TA;
implementation
function MakeA: TA;
begin
end;
function TA.Mk: TA;
begin
end;
function TA.Mk2(I: Integer): TA;
begin
end;
procedure Go(B: TA; O: TObject; I: Integer);
const
  CL: record X: Integer; end = (
    X: 1); //@ recanon uRc.Go.CL.X
var
  V: Integer;
  G: TGen<TPt>;
begin
  V:= B.Count; //@ control uRc.TA.Count
  V:= MakeA().Count; //@ control uRc.TA.Count
  V:= (O as TA).Count; //@ control uRc.TA.Count
  V:= (MakeA()).Count; //@ paren uRc.TA.Count
  V:= (MakeA).Count; //@ paren uRc.TA.Count
  V:= (B).Count; //@ paren uRc.TA.Count
  V:= ((B)).Count; //@ paren uRc.TA.Count
  V:= (B.Mk()).Count; //@ paren uRc.TA.Count
  V:= (B.Mk).Count; //@ paren uRc.TA.Count
  V:= (B.Mk2(1)).Pt.X; //@ paren uRc.TPt.X
  V:= (TA(O)).Count; //@ paren uRc.TA.Count
  V:= (B.Pt).X; //@ paren uRc.TPt.X
  V:= CA.X; //@ recanon uRc.CA.X
  V:= CL.X; //@ recanon uRc.Go.CL.X
  V:= CG.Val.X; //@ recgen uRc.TPt.X
  V:= G.Val.X; //@ recgen uRc.TPt.X
  V:= (B + I).Count; //@ empty -
  V:= (MakeGone()).Count; //@ empty -
end;
end.
