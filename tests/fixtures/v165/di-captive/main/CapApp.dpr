program CapApp;

{ Fixture v165 D3a (rule di-captive-dependency). The program body is the
  composition root. A line that must report carries "// FIRE <rule>"; every
  other line must stay silent. }

uses
  CapIntf in 'CapIntf.pas',
  CapImpls in 'CapImpls.pas',
  CapConfig in 'CapConfig.pas';

begin
  RegisterCaptive;
  GlobalContainer.Build;
end.