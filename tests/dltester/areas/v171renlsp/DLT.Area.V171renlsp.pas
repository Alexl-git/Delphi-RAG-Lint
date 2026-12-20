unit DLT.Area.V171renlsp;

/// <summary>Area manifest "v171renlsp": tests of the 1.71 lane RENLSP (the rename paths of `lint --fix` and the LSP on
/// lines with non-ASCII text).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V171renlsp.NonAscii;  // dl:ok unused-unit-in-uses -- area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.