unit OMain;

{ The overloads of a class and of its class helper are one set: the arguments choose. }

interface

type
  TA = class
    function F(A: Integer): string; overload;
    function F(const A: string): string; overload;
    function G(A: Integer): string;
    function H(A: Integer): string; overload;
    function K(A, B: Integer): string; overload;
  end;

  TAHelper = class helper for TA
    function F(A: PByte): string; overload;
    function G(const A: string): string; overload;
    function H(A: Integer): string; overload;
    function K(A: Integer): string; overload;
  end;

procedure Run;

implementation

function TA.F(A: Integer): string;
begin
  Result:= 'OMain.TA.F';
end;

function TA.F(const A: string): string;
begin
  Result:= 'OMain.TA.F';
end;

function TA.G(A: Integer): string;
begin
  Result:= 'OMain.TA.G';
end;

function TA.H(A: Integer): string;
begin
  Result:= 'OMain.TA.H';
end;

function TA.K(A, B: Integer): string;
begin
  Result:= 'OMain.TA.K';
end;

function TAHelper.F(A: PByte): string;
begin
  Result:= 'OMain.TAHelper.F';
end;

function TAHelper.G(const A: string): string;
begin
  Result:= 'OMain.TAHelper.G';
end;

function TAHelper.H(A: Integer): string;
begin
  Result:= 'OMain.TAHelper.H';
end;

function TAHelper.K(A: Integer): string;
begin
  Result:= 'OMain.TAHelper.K';
end;

procedure P(const AId, ATarget: string);
begin
  Writeln(AId, '|', ATarget);
end;

procedure Run;
var
  A: TA;
  B: PByte;
  I: Integer;
begin
  A:= TA.Create;
  B:= nil;
  I:= 1;
  P('dot-int', A.F(1));
  P('dot-int-var', A.F(I));
  P('dot-text', A.F('x'));
  P('dot-pointer', A.F(B));
  P('dot-nil', A.F(nil));
  P('dot-other-text', A.G('x'));
  P('dot-other-int', A.G(1));
  P('dot-same', A.H(1));
  P('dot-one', A.K(1));
  P('dot-two', A.K(1, 2));
  with A do
  begin
    P('with-int', F(1));
    P('with-int-var', F(I));
    P('with-text', F('x'));
    P('with-pointer', F(B));
    P('with-same', H(1));
    P('with-one', K(1));
    P('with-two', K(1, 2));
  end;
  A.Free;
end;

end.
