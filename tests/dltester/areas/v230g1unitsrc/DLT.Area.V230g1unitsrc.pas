unit DLT.Area.V230g1unitsrc;

/// <summary>Area manifest "v230g1unitsrc": DLTester tests of the 2.3 lane G1UNITSRC (each index --all section
/// runs with its own used-unit source, never the one a previous section installed).</summary>
/// <remarks>No PowerShell runner: Delphi-only.</remarks>

interface

implementation

uses
  DLT.V230g1unitsrc.SectionUnitSource;  // dl:ok used-unit-not-resolvable@bd51 -- REVIEWED 2026-12-21 LZ23-1: area manifest by design: DLTester1.dpr lists only this Area unit; its uses line links the sibling test unit (found on the area search path) so its initialization registers the DUnitX fixture

end.
