program HotApp;

{ Fixture v165 D3b (rule di-resolve-in-hot-handler). A line that must report
  carries "// FIRE <rule>"; every other line must stay silent. }

uses
  HotIntf in 'HotIntf.pas',
  HotForm in 'HotForm.pas',
  HotConfig in 'HotConfig.pas';

begin
  RegisterHot;
  GlobalContainer.Build;
end.