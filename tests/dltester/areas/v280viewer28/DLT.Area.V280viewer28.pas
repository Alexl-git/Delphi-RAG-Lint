unit DLT.Area.V280viewer28;  // dl:ok unit-used-by-no-unit -- area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v280viewer28": the started graph viewer, the library rebuild item, the re-parse time of `info` and the
/// filter bar of the rules editor (VIEWER28, 2.8).</summary>

interface

implementation

uses
  DLT.V280viewer28.Tests;  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
