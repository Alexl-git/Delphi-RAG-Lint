unit uTwice;

interface

type
  TBaseList = class
  protected
    procedure Fill(pCount: Integer); virtual;
    procedure Done; virtual;
  end;

  TMyList = class(TBaseList)
  private
    FEarly: Boolean;
  protected
    procedure Fill(pCount: Integer); override;
    procedure Done; override;
  end;

  TOtherList = class(TBaseList)
  protected
    procedure Done; override;
  end;

implementation

procedure TBaseList.Fill(pCount: Integer);
begin
  Writeln(pCount);
end;

procedure TBaseList.Done;
begin
  Writeln(ClassName);
end;

procedure TMyList.Fill(pCount: Integer);
begin
  inherited Fill(1);
  inherited Fill(pCount);
end;

procedure TMyList.Done;
begin
  if FEarly then
    inherited;
  Writeln(1);
  if not FEarly then
    inherited;
end;

procedure TOtherList.Done;
begin
  inherited;
  Writeln(1);
  inherited; // HIT
end;

end.
