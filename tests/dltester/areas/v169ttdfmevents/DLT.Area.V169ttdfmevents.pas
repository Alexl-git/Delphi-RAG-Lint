unit DLT.Area.V169ttdfmevents;

/// <summary>Area manifest "v169ttdfmevents": tests of the 1.69 lane TT-DFM-EVENTS (volatile grid event regions; grid view events in the repository).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V169ttdfmevents.InheritView,  // dl:ok unused-unit-in-uses@3a0f -- REVIEWED 2026-12-16 TTDFM-INHERIT: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169ttdfmevents.DfmViewRead,  // dl:ok unused-unit-in-uses@1ec0 -- REVIEWED 2026-12-16 TTDFM-INHERIT: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169ttdfmevents.ViewWrite,  // dl:ok unused-unit-in-uses@7759 -- REVIEWED 2026-12-15 TT-DFM-EVENTS: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169ttdfmevents.ViewRead,  // dl:ok unused-unit-in-uses@51fc -- REVIEWED 2026-12-15 TT-DFM-EVENTS: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.V169ttdfmevents.Regions;  // dl:ok unused-unit-in-uses@1480 -- REVIEWED 2026-12-15 TT-DFM-EVENTS: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
