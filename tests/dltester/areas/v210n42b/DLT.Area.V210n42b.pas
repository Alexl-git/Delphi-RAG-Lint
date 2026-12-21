unit DLT.Area.V210n42b;

/// <summary>Area manifest "v210n42b": tests of lane N42B (taint-ssrf / taint-sources rows for REST.Client, System.Net.URLClient, SOAP and WinInet).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V210n42b.Sinkfam;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-20 N42B: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.