unit uThird;

{ the second program runs this beside uSecond }

interface

procedure RegisterThird;

implementation

uses
  Spring.Container, uShapes;

procedure RegisterThird;
begin
  GlobalContainer.RegisterType<IShape, TRound>; // HIT di-duplicate-registration
end;

end.