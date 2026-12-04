unit uP;

interface

type
  TPoint2 = record
    Alpha: Integer;
  end;

  TRun = class
  public
    procedure Go;
  end;

  TRunHelper = class helper for TRun
  public
    procedure Go;
  end;

var
  GLib: TPoint2;

implementation

procedure TRun.Go;
begin
end;

procedure TRunHelper.Go;
begin
  inherited Go; // H1
end;

end.
