unit DLT.Area.Misc;  // dl:ok unit-used-by-no-unit@c7a5 -- REVIEWED 2026-12-03 DTEST1b: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "misc": DLTester twins of PowerShell runners (DTEST1b). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.Misc.AsmQuotes,  // dl:ok unused-unit-in-uses@3ca7 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.Bom,  // dl:ok unused-unit-in-uses@d569 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.Expr,  // dl:ok unused-unit-in-uses@0577 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.ExprExt,  // dl:ok unused-unit-in-uses@1df3 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.IncludeModes,  // dl:ok unused-unit-in-uses@fec2 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.IncludeResolve,  // dl:ok unused-unit-in-uses@1265 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.IndexIncludeDefines,  // dl:ok unused-unit-in-uses@b84c -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.Lexer,  // dl:ok unused-unit-in-uses@3a7a -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.OracleControl,  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 PSF22A2: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.OracleCorpus,  // dl:ok unused-unit-in-uses@eb9c -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.AllowCommand,  // dl:ok unused-unit-in-uses@33c5 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.AllowRefusesCodelessLine,  // dl:ok unused-unit-in-uses@96b3 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.MarkerMisplacedVsChanged,  // dl:ok unused-unit-in-uses@5687 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.ReviewMarkerE2e,  // dl:ok unused-unit-in-uses@b152 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.ReviewMarkerProse,  // dl:ok unused-unit-in-uses@1003 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.MspSplitArglist,  // dl:ok unused-unit-in-uses@acf4 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.QueryDescendantsExitcode,  // dl:ok unused-unit-in-uses@e0a8 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.QueryImplementorsAlias,  // dl:ok unused-unit-in-uses@4eb8 -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.Misc.SyntaxCountVerb;  // dl:ok unused-unit-in-uses@d76f -- REVIEWED 2026-12-03 DTEST1b: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.