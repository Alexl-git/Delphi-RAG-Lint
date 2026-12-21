unit DLT.Area.V230methbody;

/// <summary>Area manifest "v230methbody": DLTester tests of the 2.3 lane METHBODY23 (extraction): a free routine
/// body and a method body of the same name each bind to their own declaration.</summary>
/// <remarks>No PowerShell runner: Delphi-only. Every engine call is a spawned or in-process engine.</remarks>

interface

implementation

uses
  DLT.V230methbody.SameName;  // dl:ok used-unit-not-resolvable@b29a -- REVIEWED 2026-12-21 LZ23-1: area manifest by design: DLTester1.dpr lists only this Area unit; its uses line links the sibling test unit (found on the area search path) so its initialization registers the DUnitX fixture

end.
