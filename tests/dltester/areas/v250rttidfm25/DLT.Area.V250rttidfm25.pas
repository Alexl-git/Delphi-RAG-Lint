unit DLT.Area.V250rttidfm25;  // dl:ok unit-used-by-no-unit@c202 -- REVIEWED 2026-12-23 RTTIDFM25: area manifest by design: the tester dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v250rttidfm25": rtti-unavailable keeps the published-record-property finding for a class with its own Writer and Reader when an indexed .dfm instantiates the class or a descendant (2.5 RTTIDFM25).</summary>
/// <remarks>Run RED against the FPFIX25-7 engine and GREEN against the fixed one by setting DLTESTER_ENGINE_EXE.</remarks>

interface

implementation

uses
  DLT.V250rttidfm25.Rules;

end.