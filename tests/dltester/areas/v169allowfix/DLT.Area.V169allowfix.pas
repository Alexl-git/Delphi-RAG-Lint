unit DLT.Area.V169allowfix;

/// <summary>Area manifest "v169allowfix": DLTester tests of the 1.69 lane ALLOW-FIX (`allow --fix-line --apply`
/// must not delete a neighbouring finding's dl:ok marker).</summary>
/// <remarks>No PowerShell runner: Delphi-only. Every engine call is a spawned engine.</remarks>

interface

implementation

uses
  DLT.V169allowfix.Neighbour,
  DLT.V169allowfix.NonUses,
  DLT.V169allowfix.YadfMirror;

end.
