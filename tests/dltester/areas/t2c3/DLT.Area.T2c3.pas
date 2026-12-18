unit DLT.Area.T2c3;  // dl:ok unit-used-by-no-unit@e9f8 -- REVIEWED 2026-12-04 DLINT: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "t2c3": DLTester twins of PowerShell runners (DTEST2c helper 3, convert_apply_*). Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T2c3.AncestorOrder,  // dl:ok unused-unit-in-uses@6ca3 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.Atomic,  // dl:ok unused-unit-in-uses@0de1 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.BackupSet,  // dl:ok unused-unit-in-uses@5742 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.Batch,  // dl:ok unused-unit-in-uses@7c34 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.BookNothingToDo,  // dl:ok unused-unit-in-uses@130a -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.BookWarn,  // dl:ok unused-unit-in-uses@338b -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.ChildPos,  // dl:ok unused-unit-in-uses@75a7 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.Collections,  // dl:ok unused-unit-in-uses@3ef5 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.DefaultValues,  // dl:ok unused-unit-in-uses@9d09 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.Descendants,  // dl:ok unused-unit-in-uses@8e1b -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.DfmFacts,  // dl:ok unused-unit-in-uses@252a -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.Encoding,  // dl:ok unused-unit-in-uses@e158 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.GlyphFraming,  // dl:ok unused-unit-in-uses@2a65 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.IndexPrecondition,  // dl:ok unused-unit-in-uses@522a -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.InheritedInst,  // dl:ok unused-unit-in-uses@53d4 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.InheritedChainBytes,  // dl:ok unused-unit-in-uses@39fa -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.InheritedCollection,  // dl:ok unused-unit-in-uses@37a1 -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.InterfaceUses,  // dl:ok unused-unit-in-uses@470f -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.LinkCarry,  // dl:ok unused-unit-in-uses@3bab -- REVIEWED 2026-12-03 DTEST2c: area manifest: linked for the unit's initialization (DUnitX fixture registration)
  DLT.T2c3.Multiblock,  // dl:ok unused-unit-in-uses@0000 -- REVIEWED 2026-12-18 TESTCONVAD - area manifest, linked for the unit initialization (DUnitX registration)
  DLT.T2c3.Multidb,  // dl:ok unused-unit-in-uses@0000 -- REVIEWED 2026-12-18 TESTCONVAD - area manifest, linked for the unit initialization (DUnitX registration)
  DLT.T2c3.OldPlatformEnum,  // dl:ok unused-unit-in-uses@0000 -- REVIEWED 2026-12-18 TESTCONVAD - area manifest, linked for the unit initialization (DUnitX registration)
  DLT.T2c3.OnlyType,  // dl:ok unused-unit-in-uses@0000 -- REVIEWED 2026-12-18 TESTCONVAD - area manifest, linked for the unit initialization (DUnitX registration)
  DLT.T2c3.OnlyAll,  // dl:ok unused-unit-in-uses@0000 -- REVIEWED 2026-12-18 TESTCONVAD - area manifest, linked for the unit initialization (DUnitX registration)
  DLT.T2c3.PasUses,  // dl:ok unused-unit-in-uses@0000 -- REVIEWED 2026-12-18 TESTCONVAD - area manifest, linked for the unit initialization (DUnitX registration)
  DLT.T2c3.SemanticsControls,  // dl:ok unused-unit-in-uses@0000 -- REVIEWED 2026-12-18 TESTCONVAD - area manifest, linked for the unit initialization (DUnitX registration)
  DLT.T2c3.SemanticsCore,  // dl:ok unused-unit-in-uses@0000 -- REVIEWED 2026-12-18 TESTCONVAD - area manifest, linked for the unit initialization (DUnitX registration)
  DLT.T2c3.StaleDfm,  // dl:ok unused-unit-in-uses@0000 -- REVIEWED 2026-12-18 TESTCONVAD - area manifest, linked for the unit initialization (DUnitX registration)
  DLT.T2c3.StripDb,  // dl:ok unused-unit-in-uses@0000 -- REVIEWED 2026-12-18 TESTCONVAD - area manifest, linked for the unit initialization (DUnitX registration)
  DLT.T2c3.TailUnit,  // dl:ok unused-unit-in-uses@0000 -- REVIEWED 2026-12-18 TESTCONVAD - area manifest, linked for the unit initialization (DUnitX registration)
  DLT.T2c3.TargetFreshness;  // dl:ok unused-unit-in-uses@0000 -- REVIEWED 2026-12-18 TESTCONVAD - area manifest, linked for the unit initialization (DUnitX registration)

end.