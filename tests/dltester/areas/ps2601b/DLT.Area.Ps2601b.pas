unit DLT.Area.Ps2601b;  // dl:ok unit-used-by-no-unit@af5b -- REVIEWED 2026-12-24 SELFLZ26: area manifest, listed by the tester program only

/// <summary>Area manifest "ps2601b": DLTester twin of tests\lint-store\enclosing-attribution\verify.ps1 (PS26-01B, 2.6). Twinned list: TWINNED.txt in this folder; label maps: PARITY.tsv and RED.tsv.</summary>
/// <remarks>Check-for-check twin: every assertion of the probe (tests\dltester\parity\labels) is mapped by PARITY.tsv to a twin test and each has a RED row. The twin writes only a scratch folder; no real database is touched.</remarks>

interface

implementation

uses
  DLT.Ps2601b.EnclosingAttribution;

end.