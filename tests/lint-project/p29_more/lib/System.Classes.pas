unit System.Classes;

interface

type
  TComponent = class
  public
    procedure Loaded; virtual;
  end;

  TPanel = class(TComponent)
  public type
    TOrientation = (poAcross, poDown);
  public
    procedure Paint; virtual;
  end;

implementation

procedure TComponent.Loaded;
begin
  Free;
end;

procedure TPanel.Paint;
begin
  Free;
end;

end.