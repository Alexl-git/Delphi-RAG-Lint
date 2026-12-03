program NoBuildApp;

{ Fixture v165 D3b (rule di-build-missing): registrations, and no call to
  Build anywhere in the project. The finding sits on the first registration. }

uses
  XIntf in 'XIntf.pas',
  NoBuildCfg in 'NoBuildCfg.pas';

begin
  ConfigureAll;
end.