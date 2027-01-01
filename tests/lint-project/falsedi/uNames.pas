unit uNames;

interface

procedure RegisterNamed;
procedure RegisterMakers;
procedure RegisterTwo;
procedure RegisterTwice;

implementation

uses
  Spring.Container, uShapes;

const
  ROUND = 'round';
  SQUARE = 'square';

{ two names are two services }
procedure RegisterNamed;
begin
  GlobalContainer.RegisterType<IShape, TRound>('round');
  GlobalContainer.RegisterType<IShape, TSquare>('square');
end;

{ the name stands behind the function that makes the object }
procedure RegisterMakers;
begin
  GlobalContainer.RegisterType<IShape, TRound>(
    function: TRound
    begin
      Result:= TRound.Create;
    end, 'first');
  GlobalContainer.RegisterType<IShape, TRound>(
    function: TRound
    begin
      Result:= TRound.Create;
    end, 'second');
end;

{ two containers }
procedure RegisterTwo;
begin
  var Own:= TContainer.Create;
  var Other:= TContainer.Create;
  Own.RegisterType<IColor, TRed>(ROUND);
  Other.RegisterType<IColor, TRed>(ROUND);
  Other.RegisterType<IColor, TRed>(SQUARE);
  Own.Build;
  Other.Build;
end;

procedure RegisterTwice;
begin
  GlobalContainer.RegisterType<IColor, TRed>('red');
  GlobalContainer.RegisterType<IColor, TRed>('red'); // HIT di-duplicate-registration
end;

end.