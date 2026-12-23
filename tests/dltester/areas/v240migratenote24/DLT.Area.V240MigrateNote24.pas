unit DLT.Area.V240MigrateNote24;

/// <summary>Area manifest "v240migratenote24": the layout-v2 "manifest migrate --apply" note is
/// shown once per exe-side manifest per machine, not on every run.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V240MigrateNote24.NoteOnce;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-23 MIGRATENOTE24: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.