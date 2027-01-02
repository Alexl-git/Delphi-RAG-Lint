unit uCounter;

{ undocumented-check-suppression. One step of a counter between off and on says itself why the check is off. }

interface

type
  TList1 = class
  strict private
    FVersion: Integer;
    FHash: Cardinal;
  public
    procedure Touch;
    procedure Undo;
    procedure Long;
    procedure Two(pKey: Cardinal);
    procedure Never;
  end;

implementation

procedure TList1.Touch;
begin
  {$Q-}
  Inc(FVersion);
  {$IFDEF OVERFLOWCHECKS_ON}{$Q+}{$ENDIF}
end;

procedure TList1.Undo;
begin
  {$Q-}{$R-}
  Dec(Self.FVersion);
  {$Q+}{$R+}
end;

procedure TList1.Long;
begin
  if FHash > 0 then
    {$Q-}
    Inc(PInteger(@FVersion)^)
    {$IFDEF OVERFLOWCHECKS_ON}{$Q+}{$ENDIF}
  else
  {$OVERFLOWCHECKS OFF}
  Inc(FVersion, 2);
  {$OVERFLOWCHECKS ON}
end;

// HIT+4 undocumented-check-suppression
procedure TList1.Two(pKey: Cardinal);
begin

  {$Q-}
  FHash:= FHash * 31 + pKey;
  Inc(FVersion);
  {$Q+}
end;

// HIT+4 undocumented-check-suppression
procedure TList1.Never;
begin

  {$Q-}
  Inc(FVersion);
end;

end.
