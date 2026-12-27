unit uAsk;

interface

procedure Restore(AItem: TObject);
procedure RestoreRenewed(AItem: TObject);

implementation

procedure Restore(AItem: TObject);
var
  Saved: Integer;
begin
  if AItem <> nil then Saved:= AItem.InstanceSize;
  if Assigned(AItem) then Writeln('item');
  if AItem <> nil then Writeln(Saved); // OK maybe-used-before-assignment
end;

procedure RestoreRenewed(AItem: TObject);
var
  Saved: Integer;
begin
  if AItem <> nil then Saved:= AItem.InstanceSize;
  Renew(AItem);
  if AItem <> nil then Writeln(Saved); // HIT maybe-used-before-assignment
end;

end.