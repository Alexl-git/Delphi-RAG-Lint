program BuildUnitApp;

{ Fixture v165 D3b (rule di-build-missing): Build is called from a unit, not
  from the program body -- the project builds its container. Silent. }

uses
  XIntf in 'XIntf.pas',
  BuildUnitCfg in 'BuildUnitCfg.pas';

begin
  ConfigureAll;
end.