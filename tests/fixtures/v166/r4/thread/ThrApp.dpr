program ThrApp;

{ Fixture v166 R4 (rule di-per-thread-in-task). A line that must report carries "// FIRE <rule>";
  every other line must stay silent. }

uses
  ThrIntf in 'ThrIntf.pas',
  ThrConfig in 'ThrConfig.pas',
  ThrWork in 'ThrWork.pas';

begin
  RegisterThr;
  GlobalContainer.Build;
  RunAll;
end.