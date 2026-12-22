unit DLT.Area.V230fpfix23d;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 FPFIX23D: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230fpfix23d": tests of the 2.3 lane FPFIX23D (used-as-enum on a tree-sitter NodeType,
/// unused-loop-variable on a bounded walk guard, ignored-must-use-result on TDictionary.TryGetValue).</summary>

interface

implementation

uses
  DLT.V230fpfix23d.Rules;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 FPFIX23D: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
