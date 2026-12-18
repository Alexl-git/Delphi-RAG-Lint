unit InfUse;

interface

uses
  InfDefs;

type
  THost = class
  private
    FOut: TOuter;
  public
    procedure Run;
  end;

procedure Plain(O: TOuter; Bag: TFooBag);
procedure Traps(O: TOuter; W: TShadow; pC: Boolean);

implementation

procedure THost.Run;
begin
  var M1 := FOut.Inner.Items[0];
  M1.Bar;
  for var M2 in FOut.Inner.Items do
    M2.Bar;
end;

procedure Plain(O: TOuter; Bag: TFooBag);
begin
  var C0: TFoo := O.Inner.FFoo;
  C0.Bar;
  var A1 := O.Inner.FFoo;
  A1.Bar;
  var A2 := O.Inner.Items[0];
  A2.Bar;
  var A3 := O.Inner.Foos[1];
  A3.Bar;
  for var A4 in O.Inner.Items do
    A4.Bar;
  for var A5 in O.Inner.All do
    A5.Bar;
  for var A6 in O.SubAt(1).Items do
    A6.Bar;
  for var A7 in O.SubAt(1).All() do
    A7.Bar;
  var A8 := O.SubAt(1).FFoo;
  A8.Bar;
  for var A9 in Bag do
    A9.Bar;
  for var A10 in O.Bag do
    A10.Bar;
  var A11 := O.Inner.Same('x');
  A11.Bar;
  for var A12 in O.Inner.Rows[0] do
    A12.Bar;
  var B := O.Inner;
  var A13 := B.Items[0];
  A13.Bar;
end;

procedure Traps(O: TOuter; W: TShadow; pC: Boolean);
begin
  var X1 := O.Inner.Items[0] = nil;
  X1.Bar;
  var X2 := O.Inner.Mix(1);
  X2.Bar;
  var X4 := if pC then O.Inner.FFoo else O.Inner.Other;
  X4.Bar;
  for var X5 in O.Inner.Items + O.Inner.All do
    X5.Bar;
  with W do
  begin
    var X7 := O.Inner.FFoo;
    X7.Bar;
  end;
  for var X8 in O.Inner do
    X8.Bar;
  var X9 := O.Inner.Grid[0];
  X9.Bar;
  var X10 := O.Inner.FFoo.Missing;
  X10.Bar;
  var X11 := O.Inner.OnGet(1);
  X11.Bar;
  var X12 := O.Inner.Items;
  X12.Bar;
end;

end.
