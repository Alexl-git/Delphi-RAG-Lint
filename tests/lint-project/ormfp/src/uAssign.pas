unit uAssign;

interface

type
  TMine = class(TObject)
  private
    FName: string;
    FSize: Integer;
    FColor: Integer;
  public
    procedure Assign(pSource: TObject);
    procedure AssignTo(pDest: TObject);
    property Name: string read FName write FName;
    property Size: Integer read FSize write FSize;
    property Color: Integer read FColor write FColor;
  end;

implementation

procedure TMine.Assign(pSource: TObject);
begin
  with pSource as TMine do
  begin
    FName:= Name; // HIT self-assignment
    FSize:= Size;
  end;
end;

procedure TMine.AssignTo(pDest: TObject);
begin
  with pDest as TMine do
  begin
    Name:= FName; // HIT self-assignment, with-hides-outer-symbol
    Color:= 1;
  end;
end;

end.
