unit uFxBase;

{ FPFIX25-7 fixture base: an interface IFxDrawer, a class TFxBaseDrawer with a virtual Draw, a NativeInt Tag holder and an
  Integer-taking routine. The other units of this folder use it. }

interface

type
  IFxDrawer = interface
    procedure Draw(AIndex: Integer);
  end;

  TFxBaseDrawer = class(TObject)
  public
    procedure Draw; virtual;
  end;

  TFxTagged = class(TObject)
  public
    Tag: NativeInt;
  end;

procedure FxTakeInt(AValue: Integer);

implementation

procedure TFxBaseDrawer.Draw;
begin
end;

procedure FxTakeInt(AValue: Integer);
begin
end;

end.
