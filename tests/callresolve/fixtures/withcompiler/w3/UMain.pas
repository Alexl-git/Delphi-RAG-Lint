unit UMain;

interface

uses System.SysUtils, System.Types, System.Classes, ULib;

type
  TBig = class
  strict private
    function SP: string;
  private
    function Pv: string;
  public
    type
      TIn = class
      public
        function SP: string;
        procedure Go(pBig: TBig);
      end;
    procedure Other(pBig: TBig);
  end;
  TYKid = class(TY)
  public
    type
      TYIn = class
        function YProt: string;
        procedure GoY(pKid: TYKid);
      end;
  end;
  TYHelper = class helper for TY
  public
    procedure GoH(pY: TY);
  end;
  THost = class
  private
    FB: TB;
    FC: TC;
    FX: TX;
    FA: TA;
  public
    constructor Create;
    function OnlyAH: string;
    function OnlyOne: string;
    function Same: string;
    function FromBase: string;
    function YProt: string;
    procedure Run;
    procedure RunX;
  end;

procedure P(const pTag, pText: string);

implementation

uses UOne, UTwo;

type
  TLateHelper = class helper for TA
  public
    function OnlyLate: string;
  end;

procedure P(const pTag, pText: string); begin Writeln(pTag, '|', pText); end;
function YProt: string; begin Result := 'UMain.YProt'; end;
function TLateHelper.OnlyLate: string; begin Result := 'UMain.TLateHelper.OnlyLate'; end;

function TBig.SP: string; begin Result := 'UMain.TBig.SP'; end;
function TBig.Pv: string; begin Result := 'UMain.TBig.Pv'; end;
function TBig.TIn.SP: string; begin Result := 'UMain.TBig.TIn.SP'; end;
procedure TBig.TIn.Go(pBig: TBig); begin with pBig do P('nested-class-sees-sp', SP); end;
procedure TBig.Other(pBig: TBig);
begin
  with pBig do P('same-class-sp', SP);
end;
function TYKid.TYIn.YProt: string; begin Result := 'UMain.TYKid.TYIn.YProt'; end;
procedure TYKid.TYIn.GoY(pKid: TYKid); begin with pKid do P('nested-in-kid-prot', YProt); end;
procedure TYHelper.GoH(pY: TY); begin with pY do P('helper-sees-prot', YProt); end;

constructor THost.Create; begin FB := TB.Create; FC := TC.Create; FX := TX.Create; FA := TA.Create; end;
function THost.OnlyAH: string; begin Result := 'UMain.THost.OnlyAH'; end;
function THost.OnlyOne: string; begin Result := 'UMain.THost.OnlyOne'; end;
function THost.Same: string; begin Result := 'UMain.THost.Same'; end;
function THost.FromBase: string; begin Result := 'UMain.THost.FromBase'; end;
function THost.YProt: string; begin Result := 'UMain.THost.YProt'; end;

procedure THost.Run;
begin
  with FB do P('b-own', InB);
  with FB do P('b-both', Both);
  with FB do P('b-inherited-a', InA);
  with FB do P('b-anc-helper', OnlyAH);
  with FB do P('b-own-helper', OnlyBH);
  with FC do P('c-both', Both);
  with FC do P('c-inherited-a', InA);
  with FC do P('c-anc-helper', OnlyAH);
  with FA do P('a-hidden-helper', OnlyAH);
end;

procedure THost.RunX;
begin
  with FX do P('x-same', Same);
  with FX do P('x-q', Q);
  with FX do P('x-only-one', OnlyOne);
  with FX do P('x-from-base', FromBase);
end;

end.
