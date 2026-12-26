unit uFreeHelp;

interface

procedure ReleaseObj(AObj: TObject);
procedure TouchObj(AObj: TObject);

implementation

procedure ReleaseObj(AObj: TObject);
begin
  if AObj <> nil then AObj.Destroy;
end;

procedure TouchObj(AObj: TObject);
begin
  if AObj <> nil then AObj.GetHashCode;
end;

end.