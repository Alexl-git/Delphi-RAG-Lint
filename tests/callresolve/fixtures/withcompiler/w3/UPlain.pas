unit UPlain;

interface

uses ULib;

type
  THostP = class
  private
    FB: TB;
    FC: TC;
    FX: TX;
    FA: TA;
  public
    constructor Create;
    function OnlyAH: string;
    procedure Run;
  end;

implementation

uses UMain;

constructor THostP.Create; begin FB := TB.Create; FC := TC.Create; FX := TX.Create; FA := TA.Create; end;
function THostP.OnlyAH: string; begin Result := 'UPlain.THostP.OnlyAH'; end;

procedure THostP.Run;
begin
  with FB do P('b-own', InB);
  with FB do P('b-both', Both);
  with FB do P('b-inherited-a', InA);
  with FB do P('b-anc-helper', OnlyAH);
  with FB do P('b-own-helper', OnlyBH);
  with FC do P('c-both', Both);
  with FC do P('c-inherited-a', InA);
  with FC do P('c-anc-helper', OnlyAH);
  with FC do P('c-prop', Pr);
  with FX do P('x-from-base', FromBase);
  with FX do P('x-from-top', FromTop);
  with FX do P('x-q', Q);
  P('dot-b-both', FB.Both);
  P('dot-b-inherited-a', FB.InA);
  P('dot-c-both', FC.Both);
  P('dot-c-inherited-a', FC.InA);
  P('dot-a-both', FA.Both);
end;

end.