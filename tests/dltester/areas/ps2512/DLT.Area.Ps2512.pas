unit DLT.Area.Ps2512;  // dl:ok unit-used-by-no-unit@cfca -- REVIEWED 2026-12-23 PS25-12: area manifest by design: DLTester1.dpr links it so its uses initialization sections register the DUnitX fixtures

/// <summary>Area manifest "ps2512": the DLTester twins of the PowerShell runners run_uri_handler (drag-lint-open.exe, the draglint:// handler, what-if only) and run_protocol_verb (`drag-lint protocol` against a scratch HKCU root), plus the proof rows (PARITY / RED / TWINNED) of the runners PS25-12 retired. Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The twins spawn drag-lint-open.exe (raw CreateProcess), the engine (TDLProcess) and reg.exe (export of the real key, read-only); registry writes go only under HKCU\Software\drag-lint-test\protocol-&lt;stamp&gt;.</remarks>

interface

implementation

uses
  DLT.Ps2512.UriHandler,
  DLT.Ps2512.ProtocolVerb;

end.
