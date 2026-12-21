unit XrfLate;

interface

uses
  XrfRtl,
  Winapi.Windows;

procedure Run;

implementation

procedure Run;
begin
  if not DeleteFile(PChar('a.tmp')) then
    Sleep(10);
  XrfOnly('b');
end;

end.
