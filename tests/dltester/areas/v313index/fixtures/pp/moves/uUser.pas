unit uUser;
interface
procedure Use;
implementation
uses uFrom;
procedure Use;
begin
  Clean;
{$IFDEF NEVERSET}
  Called;
  if Ord(eOne) = 0 then Exit;
{$ENDIF}
end;
end.
