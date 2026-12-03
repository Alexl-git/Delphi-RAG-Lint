unit uBase;

interface

type
  THelper = class
  public
    procedure Run;
  end;

  TBase = class
  protected
    FHelper: THelper;
  end;

implementation

procedure THelper.Run;
begin
end;

end.
