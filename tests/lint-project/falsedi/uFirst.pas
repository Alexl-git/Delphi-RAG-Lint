unit uFirst;

{ used by the first program only }

interface

procedure RegisterFirst;

implementation

uses
  Spring.Container, uShapes;

procedure RegisterFirst;
begin
  GlobalContainer.RegisterType<IShape, TRound>;
end;

end.