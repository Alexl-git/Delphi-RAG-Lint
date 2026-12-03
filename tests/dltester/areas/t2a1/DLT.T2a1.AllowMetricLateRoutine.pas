unit DLT.T2a1.AllowMetricLateRoutine;

/// <summary>`allow` re-measures a metric rule at lint's thresholds, so a review on routine #221 of 221 works and a
/// metric that lint does not report at that line is refused.</summary>
/// <remarks>Twin of tests\autotest\run_allow_metric_late_routine.ps1 (5 checks -> 5 tests, same expectations; allow is
/// run as a dry run, the fixture must stay unmodified). Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_allow_metric_late_routine.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1AllowMetricLateRoutineTest = class
  strict private
    FWork: string;
    FPas: string;
    FDeepLine: Integer;
    FLintText: string;
    FD, FC, FE: string;
    FDExit, FCExit, FEExit: Integer;
    FAfter: string;
  public
    /// <summary>Writes the 221-routine fixture and runs lint plus the three allow calls.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>K lint anchors deep-nesting on Deep's header.</summary>
    [Test] procedure LintAnchorsDeepNesting;
    /// <summary>D allow deep-nesting on the last routine shows a marker.</summary>
    [Test] procedure AllowDeepNestingShowsMarker;
    /// <summary>C CONTROL allow cyclomatic-complexity where lint reports none is refused.</summary>
    [Test] procedure ControlCyclomaticRefused;
    /// <summary>E CONTROL allow too-many-parameters on a 2-parameter routine is refused.</summary>
    [Test] procedure ControlTooManyParametersRefused;
    /// <summary>The fixture was not modified (dry run only).</summary>
    [Test] procedure FixtureNotModified;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.WorkDir,
  DLT.T2a1;

procedure TDLT2a1AllowMetricLateRoutineTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1latemetric');
  FPas:= TPath.Combine(FWork, 'uMany.pas');
  var L: TStringList:= TStringList.Create;
  try
    L.AddStrings(['unit uMany;', 'interface', 'implementation']);
    for var I: Integer:= 1 to 220 do  // dl:ok large-magic-number@61d2, magic-literal@61d2 -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
      L.AddStrings(['function F' + IntToStr(I) + '(A, B: Integer): Integer;', 'var', '  X, Y: Integer;', 'begin', '  X:= A;', '  Y:= B;',
        '  if X > 0 then', '    if Y > 0 then', '      X:= Y;', '  Result:= X;', 'end;']);
    FDeepLine:= L.Count + 1;
    L.AddStrings(['procedure Deep(A: Integer);', 'begin', '  if A > 0 then', '    if A > 1 then', '      if A > 2 then', '        if A > 3 then',
      '          if A > 4 then', '            if A > 5 then', '              A:= 0;', 'end;', 'end.']);
    TT2a1.PutLines(FPas, L.ToStringArray);
  finally
    L.Free;
  end;
  FLintText:= TDLEngine.Run(['lint', FPas, '--enable', 'deep-nesting'], FWork).Both;
  var D: TDLRunResult:= TDLEngine.Run(['allow', FPas, '--fix-line', IntToStr(FDeepLine), '--fix-rule', 'deep-nesting'], FWork);
  FD:= D.Both;
  FDExit:= D.ExitCode;
  var C: TDLRunResult:= TDLEngine.Run(['allow', FPas, '--fix-line', IntToStr(FDeepLine), '--fix-rule', 'cyclomatic-complexity'], FWork);
  FC:= C.Both;
  FCExit:= C.ExitCode;
  var E: TDLRunResult:= TDLEngine.Run(['allow', FPas, '--fix-line', '4', '--fix-rule', 'too-many-parameters'], FWork);
  FE:= E.Both;
  FEExit:= E.ExitCode;
  FAfter:= TT2a1.Get(FPas);
end;

procedure TDLT2a1AllowMetricLateRoutineTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AllowMetricLateRoutineTest.LintAnchorsDeepNesting;
begin
  Assert.IsTrue(TRegEx.IsMatch(FLintText, 'uMany\.pas:' + IntToStr(FDeepLine) + ':\d+\s+\[\w+\]\s+deep-nesting: Routine Deep'),
    'K lint anchors deep-nesting on Deep''s header (line ' + IntToStr(FDeepLine) + '): ' + FLintText);
end;

procedure TDLT2a1AllowMetricLateRoutineTest.AllowDeepNestingShowsMarker;
begin
  Assert.IsTrue((FDExit = 0) and FD.Contains('dl:ok deep-nesting@'), 'D allow deep-nesting on the last routine shows a marker; exit=' + IntToStr(FDExit) + ' ' + FD);
end;

procedure TDLT2a1AllowMetricLateRoutineTest.ControlCyclomaticRefused;
begin
  Assert.IsTrue((FCExit <> 0) and FC.Contains('Refusing to write'), 'C CONTROL: allow cyclomatic-complexity where lint reports none is REFUSED; exit=' + IntToStr(FCExit) + ' ' + FC);
end;

procedure TDLT2a1AllowMetricLateRoutineTest.ControlTooManyParametersRefused;
begin
  Assert.IsTrue((FEExit <> 0) and FE.Contains('Refusing to write'), 'E CONTROL: allow too-many-parameters on a 2-parameter routine is REFUSED; exit=' + IntToStr(FEExit) + ' ' + FE);
end;

procedure TDLT2a1AllowMetricLateRoutineTest.FixtureNotModified;
begin
  Assert.IsFalse(FAfter.Contains('dl:ok'), 'the fixture was not modified (dry-run only)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AllowMetricLateRoutineTest);

end.
