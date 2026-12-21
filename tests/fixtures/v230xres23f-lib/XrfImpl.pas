unit XrfImpl;

interface

uses
  Winapi.Windows;

procedure Run;

implementation

uses
  XrfRtl;

procedure Run;
begin
  if not DeleteFile('a.tmp') then
    Sleep(10);
end;

end.
