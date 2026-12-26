unit uProfile;

{ read-never-assigned: 'with' opens the record and writes its members, an opened object is not the variable; a public hook is set by other
  programs (PREC28-B). }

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

procedure CallHooks(AId: Integer);

var
  ProfileProc: procedure(AId: Integer; AText: string);
  LastId: Integer; // HIT

implementation

var
  PrivateProc: procedure(AId: Integer; AText: string); // HIT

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

procedure CallHooks(AId: Integer);
var
  Hook: procedure(AId: Integer; AText: string);
begin
  Hook := ProfileProc;
  Hook(LastId, '');
  Hook := PrivateProc;
  Hook(AId, '');
end;

end.