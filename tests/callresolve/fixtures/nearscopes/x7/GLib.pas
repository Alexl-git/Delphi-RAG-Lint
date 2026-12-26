unit GLib;

{ The class knows its helper only through the uses clause of its implementation. }

interface

type
  TA = class
    function Own: string;
    function K(A, B: Integer): string; overload;
    procedure Run;
  end;

  TTwo = class
    function Own: string;
    procedure Run;
  end;

  TTwoNear = class helper for TTwo
    function Own: string;
    function Near: string;
  end;

implementation

uses
  GHelp;

function TA.Own: string;
begin
  Result:= 'GLib.TA.Own';
end;

function TA.K(A, B: Integer): string;
begin
  Result:= 'GLib.TA.K';
end;

function TTwo.Own: string;
begin
  Result:= 'GLib.TTwo.Own';
end;

function TTwoNear.Own: string;
begin
  Result:= 'GLib.TTwoNear.Own';
end;

function TTwoNear.Near: string;
begin
  Result:= 'GLib.TTwoNear.Near';
end;

procedure P(const AId, ATarget: string);
begin
  Writeln(AId, '|', ATarget);
end;

procedure TA.Run;
begin
  P('used-own', Own);
  P('used-extra', Extra);
  P('used-one', K(1));
  P('used-two', K(1, 2));
  P('used-self', Self.Own);
end;

procedure TTwo.Run;
begin
  P('two-own', Own);
  P('two-near', Near);
  P('two-far', Far);
end;

end.