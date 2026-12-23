unit DLT.Area.V240cqstail24;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-22 v240 CQSTAIL24: area manifest, listed by the tester program only

/// <summary>Area manifest "v240cqstail24": query-name-with-effect skips a keyed cache memo (probe-guarded insert into
/// the routine's own cache field) and still reports a cache beside another write, a wrong key, a wrong branch, an
/// unguarded insert, a Clear and a probe into a field.</summary>

interface

implementation

uses
  DLT.V240cqstail24.CacheMemo;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
