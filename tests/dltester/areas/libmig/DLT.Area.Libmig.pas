unit DLT.Area.Libmig;

/// <summary>Area manifest "libmig": the 1.68 LIBMIGRATE fallback from a pre-rename platform
/// library name (library-Win64.sqlite) to its -D13 successor.</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.Libmig.LegacyLibraryDb;

end.