program MenuTreeFixture;

{ menu-tree fixture project (DLTester DLT.T4bs2.MenuTreeGuard,
  DLTester DLT.T4fs8.MenuDriftGuard, tests\MenuTreeTests.dpr). Indexed into a SCRATCH
  DB by each guard; compiled once to prove it is real Delphi; never run. }

{$APPTYPE CONSOLE}

uses
  Vcl.Forms,
  Vcl.Menus,
  MT.Wrapper in 'MT.Wrapper.pas',
  MT.Catalog in 'MT.Catalog.pas',
  MT.Builder in 'MT.Builder.pas',
  MT.Dynamic in 'MT.Dynamic.pas',
  MT.Dfm in 'MT.Dfm.pas' {FixtureForm},
  MT.TwoClass in 'MT.TwoClass.pas';

begin
  BuildMainMenu(nil);
  BuildDynamicMenu(nil);
end.
