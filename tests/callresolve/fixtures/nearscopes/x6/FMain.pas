unit FMain;

{ A descendant declared in this unit opens the protected members of its ancestors, for a cast to it and for `with`. }

interface

uses
  FLib, FMid;

type
  THack = class(TGrid);

function Prot: string;
function SProt: string;
function Priv: string;
procedure Run;

implementation

type
  THackLow = class(THackMid);

function Prot: string;
begin
  Result:= 'FMain.Prot';
end;

function SProt: string;
begin
  Result:= 'FMain.SProt';
end;

function Priv: string;
begin
  Result:= 'FMain.Priv';
end;

procedure P(const AId, ATarget: string);
begin
  Writeln(AId, '|', ATarget);
end;

procedure Run;
var
  G: TGrid;
  H: THack;
  M: THackMid;
begin
  G:= TGrid.Create;
  H:= THack.Create;
  M:= THackMid.Create;
  P('cast-prot', THack(G).Prot);
  P('var-prot', H.Prot);
  P('low-prot', THackLow(G).Prot);
  P('cast-over', THack(G).Over(1));
  with THack(G) do
  begin
    P('with-prot', Prot);
    P('with-sprot', SProt);
    P('with-priv', Priv);
    P('with-over', Over(1));
  end;
  with THackLow(G) do
    P('withlow-prot', Prot);
  with M do
  begin
    P('withmid-prot', Prot);
    P('withmid-over', Over('x'));
  end;
  with G do
    P('withplain-prot', Prot);
  G.Free;
  H.Free;
  M.Free;
end;

end.