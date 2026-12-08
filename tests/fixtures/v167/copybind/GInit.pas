unit GInit;

{ COPYBIND-167 fixture (1.67): an initialization section that calls two routines only the PROJECT build of
  the container units declares (PROJ_G). Through the library both are unbound (one init_deps '?' row); with
  the units copied both bind, one into each copy (two init_deps rows naming copy units, no '?' row).
  Read by run_reparse_acceptance_selftest.ps1 section H. }

interface

uses
  System.Classes, System.Generics.Collections;

var
  GItems: TList<Integer>;

implementation

initialization
  GClassesOnly;
  GItems.GOnly;
end.