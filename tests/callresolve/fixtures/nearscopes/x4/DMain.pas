unit DMain;

{ A class helper with a parent helper has the members of the parent too. }

interface

uses
  DLib;

type
  TNewHelper = class helper (TOldHelper) for TA
    function Two: string;
    function Fresh: string;
    function F(A: PByte): string; overload;
    procedure RunHelper;
  end;

function Hidden: string;
procedure Run;

implementation

function Hidden: string;
begin
  Result:= 'DMain.Hidden';
end;

function TNewHelper.Two: string;
begin
  Result:= 'DMain.TNewHelper.Two';
end;

function TNewHelper.Fresh: string;
begin
  Result:= 'DMain.TNewHelper.Fresh';
end;

function TNewHelper.F(A: PByte): string;
begin
  Result:= 'DMain.TNewHelper.F';
end;

procedure P(const AId, ATarget: string);
begin
  Writeln(AId, '|', ATarget);
end;

procedure TNewHelper.RunHelper;
begin
  P('in-old', Old);
  P('in-two', Two);
  P('in-own', Own);
  P('in-hidden', Hidden);
  P('in-parent-text', G('x'));
  P('in-parent-int', G(1));
  P('in-inherited', inherited Two);
end;

procedure Run;
var
  A: TA;
  B: PByte;
begin
  A:= TA.Create;
  B:= nil;
  P('dot-own', A.Own);
  P('dot-old', A.Old);
  P('dot-two', A.Two);
  P('dot-fresh', A.Fresh);
  P('dot-int', A.F(1));
  P('dot-parent-int', A.G(1));
  P('dot-parent-text', A.G('x'));
  P('dot-pointer', A.F(B));
  with A do
  begin
    P('with-own', Own);
    P('with-old', Old);
    P('with-two', Two);
    P('with-hidden', Hidden);
  end;
  A.RunHelper;
  A.Free;
end;

end.