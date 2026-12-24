unit DLT.Area.V250puritylazy25;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-23 v250 PURITYLAZY25: area manifest, listed by the tester program only

/// <summary>Area manifest "v250puritylazy25": the purity stage does not score as an own-field write the
/// creation of the object a method's field holds on first use (`if FX = nil then FX:= TX.Create`), nor the fill
/// of that new object inside the guarded block. Positive controls keep 's' / 'g'.</summary>

interface

implementation

uses
  DLT.V250puritylazy25.LazyBacking;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.