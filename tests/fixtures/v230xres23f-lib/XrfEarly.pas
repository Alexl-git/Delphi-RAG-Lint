unit XrfEarly;

interface

uses
  Winapi.Windows,
  XrfRtl;

procedure Run;

implementation

procedure Run;
begin
  if not DeleteFile('a.tmp') then
    Sleep(10);
end;

end.
