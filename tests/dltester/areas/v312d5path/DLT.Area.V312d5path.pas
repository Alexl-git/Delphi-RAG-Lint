unit DLT.Area.V312d5path;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-28 D5PATH312: area manifest, listed by the tester program only

/// <summary>Area manifest "v312d5path": programs of Delphi 1 to 7 with a .dof / .cfg and no .dproj, and units a program lists that are not there.</summary>

interface

implementation

uses
  DLT.V312d5path.MissingUnit,  // area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V312d5path.OldOptions;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.