unit DLT.Area.V250fpfix257;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-23 FPFIX25-7: area manifest by design: the tester dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250fpfix257": narrow false-positive fixes of field-created-not-freed, free-of-parameter, hides-ancestor-virtual, argument-narrows, quit-from-thread, ui-access-in-thread-typed and identifier-case-mismatch (2.5 FPFIX25-7).</summary>
/// <remarks>Run RED against the base engine and GREEN against the fixed one by setting DLTESTER_ENGINE_EXE.</remarks>

interface

implementation

uses
  DLT.V250fpfix257.Rules;

end.
