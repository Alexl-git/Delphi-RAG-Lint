program FirstApp;

uses
  Spring.Container,
  uShapes in 'uShapes.pas',
  uNames in 'uNames.pas',
  uFirst in 'uFirst.pas';

begin
  RegisterNamed;
  RegisterMakers;
  RegisterTwo;
  RegisterTwice;
  RegisterFirst;
  GlobalContainer.Build;
end.