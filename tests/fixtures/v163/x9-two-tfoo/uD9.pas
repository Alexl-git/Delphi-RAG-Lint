unit uD9;

interface

procedure CallWithB;
procedure CallWithA;

implementation

uses
  uA9, uB9, uC9;

procedure CallWithB;
var
  F: uB9.TFoo;
begin
  F := nil;
  DoIt(F);
end;

procedure CallWithA;
var
  G: uA9.TFoo;
begin
  G := nil;
  DoIt(G);
end;

procedure CallWithNil;
begin
  DoIt(nil);
end;

end.
