unit CMain;

{ Unqualified calls in the methods of a class that has a helper: one overload set, the arguments choose. }

interface

type
  TBase = class
    function Anc(A: Integer): string; overload;
    function Low1(A: Integer): string;
  end;

  TA = class(TBase)
    function F(A: Integer): string; overload;
    function F(const A: string): string; overload;
    function G(A: Integer): string;
    function H(A: Integer): string; overload;
    function K(A, B: Integer): string; overload;
    function Own: string;
    procedure Run;
    procedure RunLate;
  end;

  TBaseHelper = class helper for TBase
    function Anc(const A: string): string; overload;
    function Low1(A: Integer): string;
  end;

  TAHelper = class helper for TA
    function F(A: PByte): string; overload;
    function G(const A: string): string; overload;
    function H(A: Integer): string; overload;
    function K(A: Integer): string; overload;
    function Own: string;
    function Extra: string;
    procedure RunHelper;
  end;

  TKid = class(TA)
    procedure RunKid;
  end;

  TR = record
    function F(A: Integer): string; overload;
    procedure Run;
  end;

  TRHelper = record helper for TR
    function F(const A: string): string; overload;
    function Only: string;
  end;

function Extra: string;
function Only: string;

implementation

function Extra: string;
begin
  Result:= 'CMain.Extra';
end;

function Only: string;
begin
  Result:= 'CMain.Only';
end;

function TBase.Anc(A: Integer): string;
begin
  Result:= 'CMain.TBase.Anc';
end;

function TBase.Low1(A: Integer): string;
begin
  Result:= 'CMain.TBase.Low1';
end;

function TA.F(A: Integer): string;
begin
  Result:= 'CMain.TA.F';
end;

function TA.F(const A: string): string;
begin
  Result:= 'CMain.TA.F';
end;

function TA.G(A: Integer): string;
begin
  Result:= 'CMain.TA.G';
end;

function TA.H(A: Integer): string;
begin
  Result:= 'CMain.TA.H';
end;

function TA.K(A, B: Integer): string;
begin
  Result:= 'CMain.TA.K';
end;

function TA.Own: string;
begin
  Result:= 'CMain.TA.Own';
end;

function TBaseHelper.Anc(const A: string): string;
begin
  Result:= 'CMain.TBaseHelper.Anc';
end;

function TBaseHelper.Low1(A: Integer): string;
begin
  Result:= 'CMain.TBaseHelper.Low1';
end;

function TAHelper.F(A: PByte): string;
begin
  Result:= 'CMain.TAHelper.F';
end;

function TAHelper.G(const A: string): string;
begin
  Result:= 'CMain.TAHelper.G';
end;

function TAHelper.H(A: Integer): string;
begin
  Result:= 'CMain.TAHelper.H';
end;

function TAHelper.K(A: Integer): string;
begin
  Result:= 'CMain.TAHelper.K';
end;

function TAHelper.Own: string;
begin
  Result:= 'CMain.TAHelper.Own';
end;

function TAHelper.Extra: string;
begin
  Result:= 'CMain.TAHelper.Extra';
end;

function TR.F(A: Integer): string;
begin
  Result:= 'CMain.TR.F';
end;

function TRHelper.F(const A: string): string;
begin
  Result:= 'CMain.TRHelper.F';
end;

function TRHelper.Only: string;
begin
  Result:= 'CMain.TRHelper.Only';
end;

procedure P(const AId, ATarget: string);
begin
  Writeln(AId, '|', ATarget);
end;

procedure TA.Run;
var
  B: PByte;
  I: Integer;

  procedure Inner;
  begin
    P('nested-one', K(1));
    P('nested-own', Own);
  end;

begin
  B:= nil;
  I:= 1;
  P('in-int', F(1));
  P('in-int-var', F(I));
  P('in-text', F('x'));
  P('in-pointer', F(B));
  P('in-nil', F(nil));
  P('in-other-text', G('x'));
  P('in-other-int', G(1));
  P('in-same', H(1));
  P('in-one', K(1));
  P('in-two', K(1, 2));
  P('in-own', Own);
  P('in-extra', Extra);
  P('in-anc-int', Anc(1));
  P('in-anc-text', Anc('x'));
  P('in-low', Low1(1));
  P('self-one', Self.K(1));
  P('self-own', Self.Own);
  Inner;
end;

procedure TA.RunLate;
begin
  P('late-own', Own);
  P('late-text', G('x'));
end;

procedure TAHelper.RunHelper;
begin
  P('help-int', F(1));
  P('help-text', F('x'));
  P('help-same', H(1));
  P('help-one', K(1));
  P('help-two', K(1, 2));
  P('help-own', Own);
  P('help-low', Low1(1));
end;

procedure TKid.RunKid;
begin
  P('kid-one', K(1));
  P('kid-two', K(1, 2));
  P('kid-own', Own);
  P('kid-extra', Extra);
  P('kid-text', G('x'));
end;

procedure TR.Run;
begin
  P('rec-int', F(1));
  P('rec-text', F('x'));
  P('rec-only', Only);
end;

end.