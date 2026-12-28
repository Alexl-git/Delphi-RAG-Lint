unit DLT.Area.V311refact;

/// <summary>Area manifest "v311refact": one check of a name for all refactorings, a parameter renamed from its heading, allow without a finding.</summary>

interface

implementation

uses
  DLT.V311refact.Names,
  DLT.V311refact.ParamHeading,
  DLT.V311refact.ExtractOwner,
  DLT.V311refact.Stress,
  DLT.V311refact.Rework,
  DLT.V311refact.AllowNoFinding;   // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.
