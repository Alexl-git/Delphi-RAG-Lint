unit FMX.Base;

interface

type
  TLibRect = record
    Top: Integer;
  end;

  TLibPanel = class(TObject)
  public
    procedure Draw;
  end;

var
  LibApp: TLibPanel;

implementation

procedure TLibPanel.Draw;
begin
end;

end.
