unit DLT.Area.V316cli;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-31 CLI316: area manifest, listed by the tester program only

/// <summary>Area manifest "v316cli": words the command line does not read, write-protected files, exit codes of refused repairs, undo.</summary>

interface

implementation

uses
  DLT.V316cli.Arguments,  // area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V316cli.Refused,  // area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V316cli.SqlStop,  // area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V316cli.StopNow,  // area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V316cli.Whole,  // area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V316cli.Undo;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
