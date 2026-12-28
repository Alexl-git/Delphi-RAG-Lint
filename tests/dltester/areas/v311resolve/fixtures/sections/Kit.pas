unit Kit;
interface
type
  TKit = class
  public
    procedure Go;
  end;
var
  B: TKit;
  K: Integer;
implementation
procedure TKit.Go;
begin
end;
procedure UseKit;
begin
  B.Go;
end;
initialization
  var Z: TKit:= TKit.Create;
  Z.Go;
  try
    B:= Z;
  except
    on F: TKit do F.Go;
  end;
finalization
  var Y:= TKit.Create;
  Y.Go;
end.
