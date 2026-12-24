unit DLT.Area.Ps2602a;

/// <summary>Area manifest "ps2602a": the DLTester twins of the PowerShell runners run_repo_cli_import_fb_live and run_repo_cli_seed_live (`drag-lint repo import-fb` / `seed-fb` / `refresh-schema` against a live Firebird 4), plus their proof rows (PARITY / RED / TWINNED).</summary>
/// <remarks>Both twins use the shared scratch-Firebird helper common\DLT.FbScratch.pas: a private embedded engine, databases only in the test's own scratch folder.</remarks>

interface

implementation

uses
  DLT.Ps2602a.ImportFbLive,
  DLT.Ps2602a.SeedLive;

end.