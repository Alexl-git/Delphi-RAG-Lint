unit uFxHidImpl;

{ hides-ancestor-virtual: Draw implements IFxDrawer.Draw, so it is no redeclaration of TFxBaseDrawer.Draw. }

interface

uses
  uFxBase;

type
  TFxImplDrawer = class(TFxBaseDrawer, IFxDrawer)
  public
    procedure Draw(AIndex: Integer);
  end;

implementation

procedure TFxImplDrawer.Draw(AIndex: Integer);
begin
end;

end.
