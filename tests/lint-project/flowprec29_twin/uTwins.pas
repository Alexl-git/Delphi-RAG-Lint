unit uTwins;

interface

type
  TStub = class
  private
    FCount: Integer;
  public
    constructor Create;
    procedure Tell;
  end;

  TLoner = class
  private
    FCount: Integer;
  public
    constructor Create;
    procedure Tell;
  end;

implementation

constructor TStub.Create;
begin
  FCount := 1;
end;

procedure TStub.Tell;
begin
  Inc(FCount);
end;

constructor TLoner.Create;
begin
  FCount := 1;
end;

procedure TLoner.Tell;
begin
  Inc(FCount);
end;

end.
