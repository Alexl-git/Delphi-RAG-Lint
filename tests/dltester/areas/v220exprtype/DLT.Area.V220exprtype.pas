unit DLT.Area.V220exprtype;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 EXPRTYPE: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v220exprtype": numeric overload ranking by the argument's expression type.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V220exprtype.NumRank;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 EXPRTYPE: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.