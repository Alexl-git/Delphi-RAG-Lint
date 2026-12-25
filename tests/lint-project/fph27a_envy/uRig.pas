unit uRig;

interface

type
  TRig = class
  private
    FName: string;
    FSize: Integer;
  public
    procedure Load(const pName: string);
    procedure Turn;
    procedure Stop;
    property Name: string read FName write FName;
    property Size: Integer read FSize write FSize;
  end;

implementation

procedure TRig.Load(const pName: string);
begin
  FName:= pName;
end;

procedure TRig.Turn;
begin
  Inc(FSize);
end;

procedure TRig.Stop;
begin
  FSize:= 0;
end;

end.
