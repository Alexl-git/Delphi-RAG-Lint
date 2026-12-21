unit DLT.Area.V220d12c;

/// <summary>Area manifest "v220d12c": `datamodule split --plan` refuses a module whose class has descendants in the
/// index (has-descendants): consumers of a descendant instance are invisible to the plan.</summary>

interface

implementation

uses
  DLT.V220d12c.DmSplitDescendants;  // dl:ok unused-unit-in-uses@6316 -- REVIEWED 2026-12-21 LZ22-7: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.