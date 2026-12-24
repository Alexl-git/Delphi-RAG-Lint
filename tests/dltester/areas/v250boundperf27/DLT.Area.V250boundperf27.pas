unit DLT.Area.V250boundperf27;  // dl:ok unit-used-by-no-unit@9d30 -- REVIEWED 2026-12-23 INT25-B: area manifest, listed by DLTester1.dpr for its initialization

/// <summary>Area manifest "v250boundperf27": 2.5 -- index-possibly-out-of-range over a list of many DISTINCT locals is near-linear (per-name body / list / declaration walks done once per routine, filed by name).</summary>

interface

implementation

uses
  DLT.V250boundperf27.Bounds;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 BOUNDPERF27: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
