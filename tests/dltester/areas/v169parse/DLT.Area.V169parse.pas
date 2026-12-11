unit DLT.Area.V169parse;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-11 EXT169-PARSE: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v169parse": tests of the 1.69 lane EXT169-PARSE (parser / preprocess / data-flow
/// items of the 1.69 re-parse block).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169parse.Units,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-11 EXT169-PARSE: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169parse.Index;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-11 EXT169-PARSE: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
