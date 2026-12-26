unit DLT.Area.V290pszero29;

/// <summary>Area manifest "v290pszero29": the last PowerShell runners under tests\ as DLTester twins (2.9 lane PSZERO29). Their
/// subjects are product scripts, which stay PowerShell. Evidence: TWINNED.txt, PARITY.tsv and RED.tsv of this folder.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only the files under its area folder, this
/// manifest included.</remarks>

interface

implementation

uses
  DLT.V290pszero29.InterfaceLoop,
  DLT.V290pszero29.StageScope,
  DLT.V290pszero29.VcRuntime,
  DLT.V290pszero29.CyclesFixit,
  DLT.V290pszero29.PublishRelease,
  DLT.V290pszero29.Ps5Stderr,
  DLT.V290pszero29.ReparseLibraries;

end.
