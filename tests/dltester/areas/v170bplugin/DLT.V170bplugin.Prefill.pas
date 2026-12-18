unit DLT.V170bplugin.Prefill;

/// <summary>1.70 PLUGIN170B item 2 (ALLOW-PREFILL rest): the target box of a routine report (Which exceptions escape
/// this routine, Who calls this routine, ...) opens with the routine around the caret when the caret is on a keyword,
/// a blank or anything typeat cannot resolve -- it opened empty, or with the keyword.</summary>
/// <remarks>The choice is DragLint.Plugin.ReportText.RoutineQuestionTarget (pure); the enclosing routine comes from the
/// metrics rows (DragLint.Plugin.LiveMetrics.RoutineAtLine). The wiring in Reports.pas is read from the source.
/// Category v170bplugin.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The prefill of a routine report.</summary>
  [TestFixture]
  [Category('v170bplugin')]
  TDLV170bPrefillTest = class
  public
    /// <summary>The resolved name wins; then the enclosing routine; then the bare identifier.</summary>
    [Test] procedure ResolvedThenEnclosingThenBare;
    /// <summary>The caret on `raise` inside a routine: the box holds the routine, not the keyword and not ''.</summary>
    [Test] procedure AKeywordGivesTheRoutine;
    /// <summary>Reports.pas asks the metrics rows only when typeat resolved nothing, and only for routine questions.</summary>
    [Test] procedure ReportsUsesIt;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DragLint.Plugin.ReportText,
  DLT.Paths;

const
  ROUTINE = 'Shop.Orders.TOrders.Post';

procedure TDLV170bPrefillTest.ResolvedThenEnclosingThenBare;
begin
  Assert.AreEqual('Shop.Orders.TOrders.Check', RoutineQuestionTarget('Shop.Orders.TOrders.Check', ROUTINE, 'Check'));
  Assert.AreEqual(ROUTINE, RoutineQuestionTarget('', ROUTINE, 'Total'));
  Assert.AreEqual('Total', RoutineQuestionTarget('', '', 'Total'));
  Assert.AreEqual('', RoutineQuestionTarget('', '', ''));
end;

procedure TDLV170bPrefillTest.AKeywordGivesTheRoutine;
begin
  { typeat on `raise`: resolved '' -- the old prefill was the bare 'raise' }
  Assert.AreEqual(ROUTINE, RoutineQuestionTarget('', ROUTINE, 'raise'));
  Assert.AreEqual(ROUTINE, RoutineQuestionTarget('  ', ROUTINE, ''));
end;

procedure TDLV170bPrefillTest.ReportsUsesIt;
begin
  var Src: string:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\DragLint.Plugin.Reports.pas'), TEncoding.ANSI);
  Assert.IsTrue(Src.Contains('RoutineQuestionTarget('), 'the caret path picks the target with RoutineQuestionTarget');
  Assert.IsTrue(Src.Contains('RoutineAtLine('), 'the enclosing routine comes from the metrics rows');
  Assert.IsTrue(Src.Contains('LiveMetricsCmdLine('), 'one metrics run when the rows are not cached');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170bPrefillTest);

end.
