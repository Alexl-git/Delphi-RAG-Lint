program ERApp;

{ Fixture lane v169 EXT-RESOLVE-EXPR: the extractor records a container Resolve<I> in any
  expression position, not only one that is assigned or is a statement. }

uses
  ERUse in 'ERUse.pas';

begin
  RegisterAll;
  GlobalContainer.Build;
  UseAll;
end.