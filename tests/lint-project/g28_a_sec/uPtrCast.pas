unit uPtrCast;

interface

procedure P1(AObj: TObject);
procedure P2(AObj: TObject);
implementation
// Older code used {$IFDEF WIN32} around this.
procedure P1(AObj: TObject);
var I: Integer;
begin
  I := Integer(AObj); // HIT win64-pointer-cast
  if I = 0 then Exit;
end;
procedure P2(AObj: TObject);
var I: Integer;
begin
  I := Integer(AObj); // HIT win64-pointer-cast
  if I = 0 then Exit;
end;

end.
