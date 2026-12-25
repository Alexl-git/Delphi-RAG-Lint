unit uProfile;

{ read-never-assigned: 'with' opens the record and writes its members; an opened object is not the variable (PREC28-B). }

interface

type
  TCounts = array [0 .. 9] of record
    Calls: Integer;
  end;

  TPanel = class
  public
    Width: Integer;
  end;

  TProfile = class
  private
    FCounts: TCounts;
    FPanel: TPanel; // HIT
  public
    procedure Enter(AId: Integer);
    procedure Widen;
    function Calls(AId: Integer): Integer;
  end;

implementation

procedure TProfile.Enter(AId: Integer);
begin
  with FCounts[AId] do
    Calls := 1;
end;

procedure TProfile.Widen;
begin
  with FPanel do
    Width := 10;
end;

function TProfile.Calls(AId: Integer): Integer;
begin
  Result := FCounts[AId].Calls;
end;

end.