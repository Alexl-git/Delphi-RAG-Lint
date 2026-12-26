unit uOrderBase;

interface

type
  TStore = class
  private
    FSize: Integer;
  protected
    procedure Prepare;
    procedure Load; virtual;
    procedure Later; virtual;
  public
    constructor Create(ASize: Integer);
    procedure Reload;
    property Size: Integer read FSize;
  end;

  TMiddle = class(TStore)
  end;

implementation

constructor TStore.Create(ASize: Integer);
begin
  inherited Create;
  FSize := ASize;
  Prepare;
  if FSize > 10 then Later;
end;

procedure TStore.Prepare;
begin
  Load;
end;

procedure TStore.Load;
begin
end;

procedure TStore.Later;
begin
end;

procedure TStore.Reload;
begin
  Load;
end;

end.
