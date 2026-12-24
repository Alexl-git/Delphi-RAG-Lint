unit DLT.Area.V260efffree26;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-24 v260 EFFFREE26: area manifest, listed by the tester program only

/// <summary>Area manifest "v260efffree26": the purity stage does not call a routine effect-free that writes through a
/// pointer, a dynamic array, a cast or an asm block.</summary>

interface

implementation

uses
  DLT.V260efffree26.PointerWrites;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
