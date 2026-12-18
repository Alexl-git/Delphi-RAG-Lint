unit DLT.Area.V170fixr1;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-18 FIXR1: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v170fixr1": tests of the 1.70 lane FIXR1 (R1 of the 1.70 acceptance report: a ref whose
/// name matches a class's forward and full declaration, or a cast through a uses entry the index left unresolved,
/// stays bound).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V170fixr1.SectionFail,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 FIXR1: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170fixr1.QueryReuse,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 FIXR1: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V170fixr1.Bind;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-18 FIXR1: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.