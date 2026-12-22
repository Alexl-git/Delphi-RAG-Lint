unit DLT.Area.V230sha2x23;

/// <summary>Area manifest "v230sha2x23": tests of the 2.3 lane SHA2X23 (the calls, dispatch and indirect
/// resolvers hash each call-site file once per run and share it).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230sha2x23.SharedHash;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 SHA2X23: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.