unit DLT.Area.V250purityraise25;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v250 PURITYRAISE25: area manifest, listed by the tester program only

/// <summary>Area manifest "v250purityraise25": the purity stage does not score as writing global state
/// (1) a call that builds or raises an exception -- part of a `raise` statement, or a constructor called in a
/// routine that always ends by raising; (2) the System resource-string cache (LoadResString ...); (3) a
/// System runtime data helper (CopyArray, _LStrAsg ...); (4) a constructor's write to its own instance field
/// declared in a `var` section of the type. Positive controls stay 'g'.</summary>

interface

implementation

uses
  DLT.V250purityraise25.RaisePath;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
