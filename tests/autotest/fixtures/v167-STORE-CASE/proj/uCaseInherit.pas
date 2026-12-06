unit uCaseInherit;

interface

type
  TBase = class
  public
    procedure DoWork;
  end;

  TKid = class(TBase)
  public
    procedure dowork;
  end;

  TKidExact = class(TBase)
  public
    procedure DoWork;
  end;

implementation

procedure TBase.DoWork;
begin
end;

procedure TKid.dowork;
begin
  inherited;
end;

procedure TKidExact.DoWork;
begin
  inherited;
end;

end.
