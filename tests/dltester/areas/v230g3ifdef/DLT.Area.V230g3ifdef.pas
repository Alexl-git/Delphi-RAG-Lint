unit DLT.Area.V230g3ifdef;

/// <summary>Area manifest "v230g3ifdef": DLTester tests of the 2.3 lane G3IFDEF (an empty multi-line
/// conditional block does not change the active-code fingerprint).</summary>
/// <remarks>No PowerShell runner: Delphi-only.</remarks>

interface

implementation

uses
  DLT.V230g3ifdef.EmptyBranchFp;  // dl:ok used-unit-not-resolvable@0af4 -- REVIEWED 2026-12-21 LZ23-1: area manifest by design: DLTester1.dpr lists only this Area unit; its uses line links the sibling test unit (found on the area search path) so its initialization registers the DUnitX fixture

end.
