unit uSecond;

{ used by the second program only, with uThird }

interface

procedure RegisterSecond;

implementation

uses
  Spring.Container, uShapes;

procedure RegisterSecond;
begin
  GlobalContainer.RegisterType<IShape, TSquare>;
end;

end.