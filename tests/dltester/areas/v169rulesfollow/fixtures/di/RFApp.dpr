program RFApp;

{ Fixture lane v169 RULES-FOLLOW (owner ruling 2026-12-15): di-registration-unreachable
  reports only the ROOT of an unreachable registration chain. The program body is the
  composition root. A line that must report carries the FIRE marker of the rule. }

uses
  RFTypes in 'RFTypes.pas',
  RFConfig in 'RFConfig.pas';

begin
  RegisterLiveRoot;
end.
