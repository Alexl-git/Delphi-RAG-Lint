unit DLT.Area.T5cs4;

/// <summary>Area manifest "t5cs4": DLTester twins of 15 tests\plugin runners (DTEST5C slice 4, 1.69): rename preview refusals,
/// reports text, surface split, unsaved policy, update check, usages over LSP, the 1.52 HBIDE / PLUGFRAME / TTIDE menus, the 1.54
/// field dialogs, the 1.54.1 hover note, the 1.60 chart frame, the 1.61 FR2 menu and in-process form apply, the 1.62 shutdown AV.
/// Twinned list: TWINNED.txt in this folder.</summary>
/// <remarks>Each runner compiles a console test program with dcc64 (or dcc32); its plugin units link into DLTester1 (DLTester1.dpr
/// lists them from src\delphi-plugin; the command units' ToolsAPI halves sit behind {$IFNDEF CONSOLE} and DLTester builds with
/// -CC), so the program's checks run in-process, one DUnitX test per check. The two shutdown-AV programs need a fresh process: their
/// child-mode units answer --t5cs4-threadjoin / --t5cs4-ghoststop before DUnitX starts.</remarks>

interface

implementation

uses
  DLT.T5cs4.RenamePreviewRefusals,
  DLT.T5cs4.ReportsText,  // dl:ok unused-unit-in-uses@e5d4 -- REVIEWED 2026-12-07 DTEST5C: area manifest by design: listed so the unit initialization registers its DUnitX fixtures
  DLT.T5cs4.SurfaceSplit,
  DLT.T5cs4.UnsavedPolicy,
  DLT.T5cs4.UpdateCheck,
  DLT.T5cs4.UsagesLspTransport,
  DLT.T5cs4.V152HbideMenu,
  DLT.T5cs4.V152PlugframeCmdtable,
  DLT.T5cs4.V152TtideMenu,
  DLT.T5cs4.V154Ttdialog,
  DLT.T5cs4.V1541Hovernote,
  DLT.T5cs4.V160Chartframe,  // dl:ok unused-unit-in-uses@5536 -- REVIEWED 2026-12-07 DTEST5C: area manifest by design: listed so the unit initialization registers its DUnitX fixtures
  DLT.T5cs4.V161Fr2menu,
  DLT.T5cs4.V161Ttota,
  DLT.T5cs4.V162ShutdownAv,
  DLT.T5cs4.V162ThreadJoinChild,
  DLT.T5cs4.V162GhostStopChild;

end.
