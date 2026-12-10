unit DLT.T5cs1.LiveLintFailureKeepsFindings;

/// <summary>Twin of run_live_lint_failure_keeps_findings.ps1: a live lint run that did NOT finish (timeout, spawn failure, cancel) must not publish an empty set. SOURCE guard over LiveDiagnostics.pas: F1 the provider marks a failed run (LintExit &lt; 0) on its thread, F2 the runner clears the mark before AggregateDiagnostics and reads it after, F3 the publish is skipped when the run failed and still happens otherwise.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1. Pure source-text reads (no engine); the runner's -Exe is accepted only for battery uniformity. Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_live_lint_failure_keeps_findings.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1LiveLintFailureKeepsFindingsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1LiveLintFailureKeepsFindingsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T5cs1.Common;

const
  ID_01 = 'F1  a per-thread failure mark is declared';
  ID_02 = 'F1  the LintExit < 0 branch sets it';
  ID_03 = 'F2  runner thread located';
  ID_04 = 'F2  the mark is cleared before AggregateDiagnostics';
  ID_05 = 'F2  the mark is read into a captured local after it';
  ID_06 = 'F3  the publish is guarded by the failed run';

procedure TDLT5cs1LiveLintFailureKeepsFindingsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Live: string:= TT5.Src('src\delphi-plugin\DragLint.Plugin.LiveDiagnostics.pas');
  FRec.Add(ID_01, C4Rx(Live, 'threadvar\s+GLintRunFailed\s*:\s*Boolean'));
  var FailM: TMatch:= TT5.CsS(Live, 'if\s+LintExit\s*<\s*0\s+then\s+begin(.*?)Exit;');
  var Fail: string:= TT5.GrpI(FailM, 1);
  FRec.Add(ID_02, C4Rx(Fail, 'GLintRunFailed\s*:=\s*True'), 'branch: ' + IntToStr(Length(Fail)) + ' chars');
  var Thr: string:= TT5.CsS(Live, '(?:TThread\.CreateAnonymousThread|CreateOwnedAnonymousThread)\(.*?PublishToCache\(FilePath,\s*Diags\)').Value;
  FRec.Add(ID_03, Thr <> '');
  FRec.Add(ID_04, C4Rx(Thr, '(?s)GLintRunFailed\s*:=\s*False;.*?Diags\s*:=\s*AggregateDiagnostics'));
  FRec.Add(ID_05, C4Rx(Thr, '(?s)Diags\s*:=\s*AggregateDiagnostics\(Ctx\);.*?RunFailed\s*:=\s*GLintRunFailed'));
  FRec.Add(ID_06, C4Rx(Thr, '(?s)else\s+if\s+RunFailed\s+then.*?else\s+begin\s+PublishToCache\(FilePath,\s*Diags\)'));
end;

procedure TDLT5cs1LiveLintFailureKeepsFindingsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1LiveLintFailureKeepsFindingsTest.T1LiveLintFailureKeepsFindingsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LiveLintFailureKeepsFindingsCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06]);
  TDUnitX.RegisterTestFixture(TDLT5cs1LiveLintFailureKeepsFindingsTest);

end.
