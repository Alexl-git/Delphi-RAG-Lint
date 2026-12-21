unit uLs3Worker;

{ 2.1 lane N27 (LINTSPEED3C): a thread whose Execute reaches UI code and a process-ending call
  only through routines of ANOTHER unit (uLs3Helpers), so every reach switches the scan to that
  file and back. Markers on the line a finding starts on: UI-<n> ui-access-in-thread-typed,
  QUIT-<n> quit-from-thread. }

interface

uses
  uLs3Lib, uLs3Helpers;

type
  TLs3Worker = class(TThread)
  public
    procedure Execute; override;
  end;

implementation

procedure TLs3Worker.Execute;
begin
  Ls3Paint; // UI-1
  Ls3Count;
  Ls3Stop; // QUIT-1
  Ls3Relay; // QUIT-2
  Ls3Plain;
end;

end.
