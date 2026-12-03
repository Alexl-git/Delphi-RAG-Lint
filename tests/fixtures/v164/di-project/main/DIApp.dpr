program DIApp;

{ Fixture v164 D1 (rules di-resolve-unregistered, di-duplicate-registration,
  di-registration-unreachable, di-impl-not-implementing). The program body is
  the composition root: every routine it calls is reachable. A line that must
  report carries "// FIRE <rule>"; every other line must stay silent. }

uses
  DIIntf in 'DIIntf.pas',
  DIImpls in 'DIImpls.pas',
  DIConfig in 'DIConfig.pas',
  DIConfigDead in 'DIConfigDead.pas',
  DIUse in 'DIUse.pas';

begin
  RegisterLive;
  RegisterSecond;
  ConfigSelfPair;
  RegisterImplChecks;
  GlobalContainer.Build;
  UseServices;
end.
