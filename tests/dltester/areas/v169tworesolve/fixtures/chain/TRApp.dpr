program TRApp;

{ Fixture lane v169 EXT-TWORESOLVE: a method chain holding more than one container Resolve<I>. }

uses
  TRUse in 'TRUse.pas';

begin
  RegisterAll;
  GlobalContainer.Build;
  UseAll;
end.
