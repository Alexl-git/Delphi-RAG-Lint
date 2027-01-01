program SecondApp;

uses
  Spring.Container,
  uShapes in 'uShapes.pas',
  uSecond in 'uSecond.pas',
  uThird in 'uThird.pas';

begin
  RegisterSecond;
  RegisterThird;
  GlobalContainer.Build;
end.