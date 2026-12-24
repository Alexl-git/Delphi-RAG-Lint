unit DLT.Area.V260purityfileage26;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-24 v260 PURITYFILEAGE26: area manifest, listed by the tester program only

/// <summary>Area manifest "v260purityfileage26": the purity stage does not score as a global write the lazy binding of
/// an imported routine's address (System.SysUtils FileAge -> InternalGetFileNameFromSymLink -> NTQueryObject).
/// Positive controls keep 'g'.</summary>

interface

implementation

uses
  DLT.V260purityfileage26.LazyImport;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.