unit DLT.Area.DocCache;  // dl:ok unit-used-by-no-unit@1e03 -- REVIEWED 2026-12-03 FIX165b: area manifest by design: DLTesterDocCache.dpr links it for the fixture registration in its uses' initialization

/// <summary>Area manifest "doccache" (FIX165b): links the in-process document-verb cache test.</summary>

interface

implementation

uses
  DLT.DocCache.PerDb;  // dl:ok unused-unit-in-uses@acbf -- REVIEWED 2026-12-03 FIX165b: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
