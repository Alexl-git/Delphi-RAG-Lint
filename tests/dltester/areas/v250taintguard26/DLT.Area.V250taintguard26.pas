unit DLT.Area.V250taintguard26;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-23 TAINTGUARD26: area manifest by design: the tester dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250taintguard26": taint-sql-injection drops a value checked by a whitelist guard
/// (`if not PlainIdent(X) then Exit`) before the SQL sink (2.5 TAINTGUARD26).</summary>
/// <remarks>Run RED against the base engine and GREEN against the fixed one by setting DLTESTER_ENGINE_EXE.</remarks>

interface

implementation

uses
  DLT.V250taintguard26.Rules;

end.
