unit DLT.Area.T5as5;

/// <summary>Area manifest "t5as5": DLTester twins of the PowerShell runners the DTEST5A static scan marked BLOCKED (DTEST5A slice 5,
/// 1.68): compiling runners through a shared compiler gate, library-DB runners on the scratch library copy, the stdio module smoke,
/// and autodoc / callresolve runners whose "blocker" was a keyword in a comment. Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5).</remarks>

interface

implementation

uses
  DLT.T5as5.BareFreeNoParent,
  DLT.T5as5.BareNamespaceUnitBind,
  DLT.T5as5.BaselineTests,  // dl:ok unused-unit-in-uses@718f -- REVIEWED 2026-12-07 DTEST5A: area manifest: the unit is linked for its initialization-time fixture registration
  DLT.T5as5.CallerLine,
  DLT.T5as5.CsvModuleSmoke,
  DLT.T5as5.EnumValueRefsBind,
  DLT.T5as5.ExceptionHandles,
  DLT.T5as5.FixOldFixers,
  DLT.T5as5.IndexCoverage,
  DLT.T5as5.LookupConformance,
  DLT.T5as5.RepoDescribe,
  DLT.T5as5.Returns,
  DLT.T5as5.ReturnsOwnerOrder,
  DLT.T5as5.StackedRegion;

end.
