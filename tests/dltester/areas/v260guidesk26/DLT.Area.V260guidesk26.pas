unit DLT.Area.V260guidesk26;

/// <summary>Area manifest "v260guidesk26": 2.6 -- every test area that opens a window runs on a private desktop.</summary>

interface

implementation

uses
  DLT.V260guidesk26.PoliteStop,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-24 INTPS26: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V260guidesk26.PrivateDesktop;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-24 GUIDESK26: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.