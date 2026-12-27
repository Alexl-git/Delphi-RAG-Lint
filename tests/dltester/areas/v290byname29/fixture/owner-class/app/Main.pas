// maybe-object-leak: 0
unit Main;

{ GetKind returns the class to make here and no unit in sight names a class GetKind; the stranger does }

interface

uses
  System.Classes, Types;

procedure Run(AOwner: TComponent);

implementation

procedure Run(AOwner: TComponent);
var
  Part: TPart;
begin
  Part:= GetKind.Create(AOwner);
  Part.Tag:= 1;
end;

end.
