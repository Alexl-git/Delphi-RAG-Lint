unit DLT.Area.V230streq23;  // dl:ok unit-used-by-no-unit@b598 -- REVIEWED 2026-12-21 v230 FPFIX23B: area manifest, listed by the tester program only

/// <summary>Area manifest "v230streq23": string-equality-comparison stays silent when both operands are case-normalised, when one side is a named tag constant, and inside Assert.* arguments; a genuine string = string, a member = literal and a ParamStr compare still fire.</summary>

interface

implementation

uses
  DLT.V230streq23.RuleFps;  // area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.