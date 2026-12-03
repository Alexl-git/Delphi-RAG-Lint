program BuildApp;

{ Fixture v165 D3b (rule di-register-after-build). A line that must report
  carries "// FIRE <rule>"; every other line must stay silent. The program
  calls Build, so di-build-missing stays silent here. }

uses
  XIntf in 'XIntf.pas',
  BuildCfg in 'BuildCfg.pas';

begin
  ConfigureLate;
  ConfigureInOrder;
  GlobalContainer.Build;
end.