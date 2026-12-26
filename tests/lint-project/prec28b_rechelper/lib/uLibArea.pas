unit uLibArea;

interface

type
  TLibArea = record
    Left : Integer;
    Right: Integer;
  end;
  TLibBox = TLibArea;
  TLibAreaHelper = record helper for TLibArea
    procedure Init(ALeft, ARight: Integer);
  end;

implementation

procedure TLibAreaHelper.Init(ALeft, ARight: Integer);
begin
  Left := ALeft;
  Right:= ARight;
end;

end.
