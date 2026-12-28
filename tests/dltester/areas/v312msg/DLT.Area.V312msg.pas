unit DLT.Area.V312msg;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-28 MSG312: area manifest, listed by the tester program only

/// <summary>Area manifest "v312msg": what the user is told when something is wrong with the installation, an engine, or a request.</summary>

interface

implementation

uses
  DLT.V312msg.BadDlls,
  DLT.V312msg.Starved,
  DLT.V312msg.LintArgs,
  DLT.V312msg.LooseFile,
  DLT.V312msg.Answers;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
