unit uFxHidPlain;

{ hides-ancestor-virtual: no interface here, so Draw really hides TFxBaseDrawer.Draw (positive control). }

interface

uses
  uFxBase;

type
  TFxPlainDrawer = class(TFxBaseDrawer)
  public
    procedure Draw(AIndex: Integer);
  end;

implementation

procedure TFxPlainDrawer.Draw(AIndex: Integer);
begin
end;

end.
