program SvcProg;

uses
  Vcl.SvcMgr, UWork, USvc;

begin
  Application.Initialize;
  StartupCheck;  // REACH ui-call-reachable-in-console-or-service
  Application.Run;
end.
