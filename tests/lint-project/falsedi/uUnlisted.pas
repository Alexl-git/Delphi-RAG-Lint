unit uUnlisted;

{ no program uses this unit }

interface

implementation

uses
  Spring.Container, uShapes;

initialization
  GlobalContainer.RegisterType<IShape, TSquare>;

end.