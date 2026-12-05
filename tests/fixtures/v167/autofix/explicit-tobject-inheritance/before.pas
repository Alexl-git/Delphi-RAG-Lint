unit RcfUnit;

interface

type
  TWorker = class(TObject)
  private
    FN: Integer;
  public
    procedure Bump;
  end;

  TQual = class(System.TObject)
    FM: Integer;
  end;

procedure RunAll;

implementation

procedure TWorker.Bump;
begin
  Inc(FN);
end;

procedure RunAll;
var
  W: TWorker;
  Q: TQual;
begin
  W := TWorker.Create;
  Q := TQual.Create;
  try
    W.Bump;
    Q.FM := 1;
  finally
    Q.Free;
    W.Free;
  end;
end;

end.