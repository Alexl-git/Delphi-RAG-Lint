program ChartsTests;

{ DUnitX console runner for the engine-side charts units under src\charts (diff
  core, report adapters, compare, renderers). Build and run through
  tests\charts\run_charts_tests.ps1.

  `ChartsTests --filter <prefix>` runs only the fixtures whose full name starts
  with <prefix> (DUnitX TNameFilter), e.g. `--filter ChartsTests.Diff`.

  Each later task appends its src\charts unit and its ChartsTests.<Name> case
  unit to the uses list below, one per line. }

{$APPTYPE CONSOLE}
{$STRONGLINKTYPES ON}

uses
  DRagLint.Core.DirWalk in '..\..\src\core\DRagLint.Core.DirWalk.pas',
  System.SysUtils
  , DUnitX.TestFramework
  , DUnitX.Filters
  , DUnitX.Loggers.Console
  , DRagLint.Charts.Diff in '..\..\src\charts\DRagLint.Charts.Diff.pas'
  , ChartsTests.Diff in 'ChartsTests.Diff.pas'
  , DRagLint.Charts.ReportHeader in '..\..\src\charts\DRagLint.Charts.ReportHeader.pas'
  , ChartsTests.ReportHeader in 'ChartsTests.ReportHeader.pas'
  , DRagLint.Charts.DocInsight in '..\..\src\charts\DRagLint.Charts.DocInsight.pas'
  , ChartsTests.DocInsight in 'ChartsTests.DocInsight.pas'
  , DRagLint.Charts.Adapter.Text in '..\..\src\charts\DRagLint.Charts.Adapter.Text.pas'
  , ChartsTests.AdapterText in 'ChartsTests.AdapterText.pas'
  , DRagLint.Charts.Adapter.FormsCsv in '..\..\src\charts\DRagLint.Charts.Adapter.FormsCsv.pas'
  , DRagLint.Charts.Adapter.Graph in '..\..\src\charts\DRagLint.Charts.Adapter.Graph.pas'
  , DRagLint.Charts.Adapter.Grid in '..\..\src\charts\DRagLint.Charts.Adapter.Grid.pas'
  , DRagLint.Charts.Adapters in '..\..\src\charts\DRagLint.Charts.Adapters.pas'
  , ChartsTests.Adapters in 'ChartsTests.Adapters.pas'
  , DRagLint.Charts.Process in '..\..\src\charts\DRagLint.Charts.Process.pas'
  , DRagLint.Charts.Producer in '..\..\src\charts\DRagLint.Charts.Producer.pas'
  , ChartsTests.Process in 'ChartsTests.Process.pas'
  , DRagLint.Charts.Remarks in '..\..\src\charts\DRagLint.Charts.Remarks.pas'
  , DRagLint.Charts.Snapshot in '..\..\src\charts\DRagLint.Charts.Snapshot.pas'
  , ChartsTests.RemarksSnapshot in 'ChartsTests.RemarksSnapshot.pas'
  , DRagLint.Charts.Compare in '..\..\src\charts\DRagLint.Charts.Compare.pas'
  , ChartsTests.Compare in 'ChartsTests.Compare.pas'
  , DRagLint.Charts.Render in '..\..\src\charts\DRagLint.Charts.Render.pas'
  , ChartsTests.Render in 'ChartsTests.Render.pas'
  , DRagLint.Charts.Text in '..\..\src\charts\DRagLint.Charts.Text.pas'
  , ChartsTests.CoreText in 'ChartsTests.CoreText.pas'
  , DRagLint.Charts.Index in '..\..\src\charts\DRagLint.Charts.Index.pas'
  , ChartsTests.CoreIndex in 'ChartsTests.CoreIndex.pas'
  , DRagLint.Charts.Source in '..\..\src\charts\DRagLint.Charts.Source.pas'
  , ChartsTests.CoreSource in 'ChartsTests.CoreSource.pas'
  , DRagLint.Charts.Tools in '..\..\src\charts\DRagLint.Charts.Tools.pas'
  , ChartsTests.CoreTools in 'ChartsTests.CoreTools.pas'
  , DRagLint.Charts.Dot in '..\..\src\charts\DRagLint.Charts.Dot.pas'
  , DRagLint.Charts.Viewer in '..\..\src\charts\DRagLint.Charts.Viewer.pas'
  , ChartsTests.CoreDot in 'ChartsTests.CoreDot.pas'
  , ChartsTests.Viewer in 'ChartsTests.Viewer.pas'
  , DRagLint.Charts.Checks in '..\..\src\charts\DRagLint.Charts.Checks.pas'
  , ChartsTests.CoreChecks in 'ChartsTests.CoreChecks.pas'
  , ChartsTests.CoreMemberAccess in 'ChartsTests.CoreMemberAccess.pas'
  , ChartsTests.CoreTraceFormA in 'ChartsTests.CoreTraceFormA.pas'
  , ChartsTests.CoreTraceShim in 'ChartsTests.CoreTraceShim.pas'
  , ChartsTests.CoreTraceAnchor in 'ChartsTests.CoreTraceAnchor.pas'
  , ChartsTests.CoreTraceWalk in 'ChartsTests.CoreTraceWalk.pas'
  , DRagLint.Charts.Sql in '..\..\src\charts\DRagLint.Charts.Sql.pas'
  , ChartsTests.CoreSql in 'ChartsTests.CoreSql.pas'
  , DRagLint.Charts.Columns in '..\..\src\charts\DRagLint.Charts.Columns.pas'
  , ChartsTests.CoreColumns in 'ChartsTests.CoreColumns.pas'
  , DRagLint.Charts.Chain in '..\..\src\charts\DRagLint.Charts.Chain.pas'
  , ChartsTests.CoreChain in 'ChartsTests.CoreChain.pas'
  , DRagLint.Charts.Exceptions in '..\..\src\charts\DRagLint.Charts.Exceptions.pas'
  , ChartsTests.CoreExceptions in 'ChartsTests.CoreExceptions.pas'
  , DRagLint.Charts.PsSort in '..\..\src\charts\DRagLint.Charts.PsSort.pas'
  , ChartsTests.PsSort in 'ChartsTests.PsSort.pas'
  , DRagLint.Charts.Question in '..\..\src\charts\DRagLint.Charts.Question.pas'
  , DRagLint.Charts.Ask in '..\..\src\charts\DRagLint.Charts.Ask.pas'
  , DRagLint.Charts.Facts in '..\..\src\charts\DRagLint.Charts.Facts.pas'
  , ChartsTests.Question in 'ChartsTests.Question.pas'
  , DRagLint.Charts.Q.TouchesTables in '..\..\src\charts\DRagLint.Charts.Q.TouchesTables.pas'
  , DRagLint.Charts.Q.ShownWhere in '..\..\src\charts\DRagLint.Charts.Q.ShownWhere.pas'
  , DRagLint.Charts.Q.Deps in '..\..\src\charts\DRagLint.Charts.Q.Deps.pas'
  , DRagLint.Charts.Q.ClassSurface in '..\..\src\charts\DRagLint.Charts.Q.ClassSurface.pas'
  , DRagLint.Charts.Q.EventWiring in '..\..\src\charts\DRagLint.Charts.Q.EventWiring.pas'
  , DRagLint.Charts.TestShow in '..\..\src\charts\DRagLint.Charts.TestShow.pas' { v210 N21: used by Q.TestedBy }
  , DRagLint.Charts.Q.TestedBy in '..\..\src\charts\DRagLint.Charts.Q.TestedBy.pas'
  , DRagLint.Charts.Q.ChangeImpact in '..\..\src\charts\DRagLint.Charts.Q.ChangeImpact.pas'
  , DRagLint.Charts.Q.CrossesBoundary in '..\..\src\charts\DRagLint.Charts.Q.CrossesBoundary.pas'
  , DRagLint.Charts.Q.ProtocolTrace in '..\..\src\charts\DRagLint.Charts.Q.ProtocolTrace.pas'
  , DRagLint.Charts.Q.Lifecycle in '..\..\src\charts\DRagLint.Charts.Q.Lifecycle.pas'
  , DRagLint.Charts.Q.Effects in '..\..\src\charts\DRagLint.Charts.Q.Effects.pas'
  , DRagLint.Charts.Q.FeedsFrom in '..\..\src\charts\DRagLint.Charts.Q.FeedsFrom.pas'
  , DRagLint.Charts.Q.LandsWhere in '..\..\src\charts\DRagLint.Charts.Q.LandsWhere.pas'
  , DRagLint.Charts.Q.Consumers in '..\..\src\charts\DRagLint.Charts.Q.Consumers.pas'
  , DRagLint.Charts.Q.ExceptionPaths in '..\..\src\charts\DRagLint.Charts.Q.ExceptionPaths.pas'
  , DRagLint.Charts.Q.WhoCalls in '..\..\src\charts\DRagLint.Charts.Q.WhoCalls.pas'
  , DRagLint.Charts.Q.Butterfly in '..\..\src\charts\DRagLint.Charts.Q.Butterfly.pas'
  , DRagLint.Charts.Q.Hierarchy in '..\..\src\charts\DRagLint.Charts.Q.Hierarchy.pas'
  , DRagLint.Charts.Q.Implementors in '..\..\src\charts\DRagLint.Charts.Q.Implementors.pas'
  , DRagLint.Charts.Q.Wiring in '..\..\src\charts\DRagLint.Charts.Q.Wiring.pas'
  , DRagLint.Charts.Q.Path in '..\..\src\charts\DRagLint.Charts.Q.Path.pas'
  , DRagLint.Charts.Q.Architecture in '..\..\src\charts\DRagLint.Charts.Q.Architecture.pas'
  , DRagLint.Charts.Q.Cycles in '..\..\src\charts\DRagLint.Charts.Q.Cycles.pas'
  , DRagLint.Charts.MemberAccess in '..\..\src\charts\DRagLint.Charts.MemberAccess.pas'
  , DRagLint.Charts.Q.MemberAccess in '..\..\src\charts\DRagLint.Charts.Q.MemberAccess.pas'
  , DRagLint.Charts.Trace.FormA in '..\..\src\charts\DRagLint.Charts.Trace.FormA.pas'
  , DRagLint.Charts.Trace.Shim in '..\..\src\charts\DRagLint.Charts.Trace.Shim.pas'
  , DRagLint.Charts.Trace.Anchor in '..\..\src\charts\DRagLint.Charts.Trace.Anchor.pas'
  , DRagLint.Charts.Trace.Calc in '..\..\src\charts\DRagLint.Charts.Trace.Calc.pas'
  , DRagLint.Charts.Trace.Walk in '..\..\src\charts\DRagLint.Charts.Trace.Walk.pas'
  , DRagLint.Charts.Trace.Chart in '..\..\src\charts\DRagLint.Charts.Trace.Chart.pas'
  , DRagLint.Charts.Trace.DataFlow in '..\..\src\charts\DRagLint.Charts.Trace.DataFlow.pas'
  , DRagLint.Charts.Q.RoundTrip in '..\..\src\charts\DRagLint.Charts.Q.RoundTrip.pas'
  , DRagLint.Charts.Q.ClassDiagram in '..\..\src\charts\DRagLint.Charts.Q.ClassDiagram.pas'
  , DRagLint.Charts.Q.Sequence in '..\..\src\charts\DRagLint.Charts.Q.Sequence.pas'
  , DRagLint.Charts.Q.ControlFlow in '..\..\src\charts\DRagLint.Charts.Q.ControlFlow.pas'
  , DRagLint.Charts.Q.SentNotHandled in '..\..\src\charts\DRagLint.Charts.Q.SentNotHandled.pas'
  , DRagLint.Charts.Q.DepMatrix in '..\..\src\charts\DRagLint.Charts.Q.DepMatrix.pas'
  , DRagLint.Charts.Q.MainSequence in '..\..\src\charts\DRagLint.Charts.Q.MainSequence.pas'
  , DRagLint.Charts.Q.ArchDelta in '..\..\src\charts\DRagLint.Charts.Q.ArchDelta.pas'
  , DRagLint.CLI.Coverage in '..\..\src\cli\DRagLint.CLI.Coverage.pas'
  , DRagLint.Report.TestResults in '..\..\src\report\DRagLint.Report.TestResults.pas' { v210 N20 }
  , DRagLint.CLI.Tests in '..\..\src\cli\DRagLint.CLI.Tests.pas' { v210 N20: used by Charts.TestShow / Q.TestedBy }
  , DRagLint.Ai.Credentials in '..\..\src\ai\DRagLint.Ai.Credentials.pas' { v220 AIDESC2: used by Charts.AskVerb }
  , DRagLint.Ai.Describe in '..\..\src\ai\DRagLint.Ai.Describe.pas' { v220 AIDESC2: used by Charts.AskVerb }
  , DRagLint.Charts.Q.Risk in '..\..\src\charts\DRagLint.Charts.Q.Risk.pas'
  , DRagLint.Charts.Q.Hotspots in '..\..\src\charts\DRagLint.Charts.Q.Hotspots.pas'
  , DRagLint.Charts.Q.ChangeCoupling in '..\..\src\charts\DRagLint.Charts.Q.ChangeCoupling.pas'
  , DRagLint.Core.Encoding in '..\..\src\core\DRagLint.Core.Encoding.pas'
  , DRagLint.Core.FormText in '..\..\src\core\DRagLint.Core.FormText.pas'
  , DRagLint.Charts.Q.ContainerMap in '..\..\src\charts\DRagLint.Charts.Q.ContainerMap.pas'
  , DRagLint.Charts.Q.FieldJourney in '..\..\src\charts\DRagLint.Charts.Q.FieldJourney.pas'
  , DRagLint.Charts.FormData in '..\..\src\charts\DRagLint.Charts.FormData.pas'
  , DRagLint.Charts.Q.FormDataMap in '..\..\src\charts\DRagLint.Charts.Q.FormDataMap.pas'
  , DRagLint.FieldRepo.Kinds in '..\..\src\sql\DRagLint.FieldRepo.Kinds.pas'
  , DRagLint.FieldRepo.Schema in '..\..\src\sql\DRagLint.FieldRepo.Schema.pas'
  , DRagLint.FieldRepo.Locate in '..\..\src\sql\DRagLint.FieldRepo.Locate.pas'
  , DRagLint.FieldRepo.RelationGraph in '..\..\src\sql\DRagLint.FieldRepo.RelationGraph.pas'
  , DRagLint.FieldRepo.RelationRepo in '..\..\src\sql\DRagLint.FieldRepo.RelationRepo.pas'
  , DRagLint.Charts.Q.TableRelations in '..\..\src\charts\DRagLint.Charts.Q.TableRelations.pas'
  , DRagLint.Charts.Q.FindingsMap in '..\..\src\charts\DRagLint.Charts.Q.FindingsMap.pas'
  , DRagLint.Charts.Q.ThreadMap in '..\..\src\charts\DRagLint.Charts.Q.ThreadMap.pas'
  , DRagLint.Charts.DataModule in '..\..\src\charts\DRagLint.Charts.DataModule.pas'
  , DRagLint.Query.DfmRefs in '..\..\src\query\DRagLint.Query.DfmRefs.pas'
  , DRagLint.Charts.Q.DataModuleMap in '..\..\src\charts\DRagLint.Charts.Q.DataModuleMap.pas'
  , ChartsTests.CoreTraceChart in 'ChartsTests.CoreTraceChart.pas'
  , ChartsTests.Questions in 'ChartsTests.Questions.pas'
  , DRagLint.Charts.Pairs in '..\..\src\charts\DRagLint.Charts.Pairs.pas'
  , DRagLint.Charts.Producer.Delphi in '..\..\src\charts\DRagLint.Charts.Producer.Delphi.pas'
  , ChartsTests.ProducerDelphi in 'ChartsTests.ProducerDelphi.pas'
  , DRagLint.Charts.AskVerb in '..\..\src\charts\DRagLint.Charts.AskVerb.pas'
  , ChartsTests.AskVerb in 'ChartsTests.AskVerb.pas'
  ;

const
  EXIT_FAILED = 1;
  EXIT_CRASHED = 2;
  FILTER_SWITCH = '--filter';

var
  Runner : ITestRunner;
  Results: IRunResults;
begin
  try
    if (ParamCount >= 2) and SameText(ParamStr(1), FILTER_SWITCH) then
      TDUnitX.Filter:= TNameFilter.Create(ParamStr(2));
    Runner:= TDUnitX.CreateRunner;
    Runner.UseRTTI:= True;
    Runner.FailsOnNoAsserts:= True;
    Runner.AddLogger(TDUnitXConsoleLogger.Create(True));
    Results:= Runner.Execute;
    Writeln(Format('%d passed, %d failed', [Results.PassCount, Results.FailureCount + Results.ErrorCount]));
    if not Results.AllPassed then System.ExitCode:= EXIT_FAILED;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      System.ExitCode:= EXIT_CRASHED;
    end;
  end;
end.
