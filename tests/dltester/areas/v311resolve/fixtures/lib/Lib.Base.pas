unit Lib.Base;

interface

type
  TLibRect = record
    Left: Integer;
  end;

  ELibError = class(TObject)
  public
    constructor Create(const AText: string);
  end;

  TLibList = class(TObject)
  public
    constructor Create;
    procedure Add(AValue: Integer);
  end;

  TLibPanel = class(TObject)
  public
    procedure Paint;
  end;

  TLibCounter = class(TObject)
  public
    procedure Inc(var AValue: Integer);
  end;

var
  LibApp: TLibPanel;

implementation

constructor ELibError.Create(const AText: string);
begin
end;

constructor TLibList.Create;
begin
end;

procedure TLibList.Add(AValue: Integer);
begin
end;

procedure TLibPanel.Paint;
begin
end;

procedure TLibCounter.Inc(var AValue: Integer);
begin
  AValue:= AValue + 1;
end;

end.