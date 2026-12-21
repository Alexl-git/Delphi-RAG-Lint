unit DLT.Area.V230methcmt;

/// <summary>Area manifest "v230methcmt": DLTester tests of the 2.3 lane METHCMT (extraction): a comment inside a
/// method implementation header's dotted name keeps the body's calls under that method.</summary>
/// <remarks>No PowerShell runner: Delphi-only. Every engine call is a spawned or in-process engine.</remarks>

interface

implementation

uses
  DLT.V230methcmt.HeaderComment;  // dl:ok used-unit-not-resolvable@93b0 -- REVIEWED 2026-12-21 LZ23-1: area manifest by design: DLTester1.dpr lists only this Area unit; its uses line links the sibling test unit (found on the area search path) so its initialization registers the DUnitX fixture

end.
