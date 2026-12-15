program RRApp;

{ Fixture lane v169 RULES-FOLLOW R3: di-resolve-unregistered checks a Resolve<I> in any
  expression position, not only one whose value is assigned. }

uses
  RRUse in 'RRUse.pas';

begin
  RegisterAll;
  GlobalContainer.Build;
  UseAll;
end.
