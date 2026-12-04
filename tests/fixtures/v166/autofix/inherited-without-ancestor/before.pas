unit AfUnit;

interface

type
  TWorker = class
  public
    procedure Setup;
    procedure Tidy;
  end;

procedure RunAll;

implementation

var
  GCount: Integer;

procedure TWorker.Setup;
begin
  inherited;
  Inc(GCount);
end;

procedure TWorker.Tidy;
begin
  Inc(GCount);
  INHERITED;
end;

procedure RunAll;
var
  W: TWorker;
begin
  W:= TWorker.Create;
  try
    W.Setup;
    W.Tidy;
  finally
    W.Free;
  end;
end;

end.