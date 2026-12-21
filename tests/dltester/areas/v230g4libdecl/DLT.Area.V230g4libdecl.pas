unit DLT.Area.V230g4libdecl;

/// <summary>Area manifest "v230g4libdecl": DLTester tests of the 2.3 lane G4LIBDECL (a library or folder
/// walk answers {$IF Declared(X)} and {$IF X = n} from the source of its own units).</summary>
/// <remarks>No PowerShell runner: Delphi-only.</remarks>

interface

implementation

uses
  DLT.V230g4libdecl.LibraryDeclared;  // dl:ok used-unit-not-resolvable@6a85 -- REVIEWED 2026-12-21 LZ23-1: area manifest by design: DLTester1.dpr lists only this Area unit; its uses line links the sibling test unit (found on the area search path) so its initialization registers the DUnitX fixture

end.
