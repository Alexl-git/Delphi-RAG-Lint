unit GInit2;

{ COPYBIND-167 fixture (1.67): an initialization section whose ONLY call is a routine the PROJECT build of
  System.Classes declares (PROJ_G). Through the library it is unbound (init_deps '?'); with the unit copied
  the '?' row is REPLACED by one naming the copy unit. Read by run_reparse_acceptance_selftest.ps1 section H
  (its control edits the call away, so the '?' row vanishes with no copy row). }

interface

uses
  System.Classes;

implementation

initialization
  GClassesOnly;
end.