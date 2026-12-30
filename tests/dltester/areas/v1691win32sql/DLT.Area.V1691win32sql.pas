unit DLT.Area.V1691win32sql;

/// <summary>Area manifest "v1691win32sql": 1.69.1 lane WIN32-SQLITE -- the x86 sqlite3.dll of the Win32 archive, and
/// the smoke run every packed engine must pass; 2.13: the Win32 products are built without optimiser.</summary>
/// <remarks>Delphi-only; the smoke script is a spawned pwsh.</remarks>

interface

implementation

uses
  DLT.V1691win32sql.Optimiser,
  DLT.V1691win32sql.SmokeEngine;  // dl:ok unused-unit-in-uses@c499 -- REVIEWED 2026-12-16 v1691 INT: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.