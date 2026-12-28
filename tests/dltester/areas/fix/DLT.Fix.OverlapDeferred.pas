unit DLT.Fix.OverlapDeferred;

/// <summary>A batch `--fix --apply` never applies two fixes of DIFFERENT findings whose edits overlap: the first is
/// applied, the other DEFERRED, and a second run applies what was deferred; deferral is per conflict, not per file.</summary>
/// <remarks>Twin of tests\autofix\run_fix_overlap_deferred.ps1 (c1, c2, c3 x2, c4 -> 5 tests, same expectations; the
/// two compile checks run dcc64 through rsvars.bat and pass when rsvars.bat is absent, as the old runner).
/// Category fix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Fix.Common;

type
  /// <summary>run_fix_overlap_deferred.ps1 twin.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixOverlapDeferredTest = class
  strict private
    FWork: string;
    FPass1: TFixRows;
    FPass2Applied: Integer;
    FAfter1: string;
    FAfter2: string;
    FCompile1: Boolean;
    FCompile1Detail: string;
    FCompile2: Boolean;
    FCompile2Detail: string;
    FApplied: Integer;
    FDeferred: Integer;
    FOnA: Integer;
    FNn: Integer;
    FDeferredRule: string;
  public
    /// <summary>Runs both passes once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>c1 pass 1: line 12 has both findings, 1 applied + 1 deferred.</summary>
    [Test] procedure OneAppliedOneDeferred;
    /// <summary>c2 pass 1 output compiles.</summary>
    [Test] procedure Pass1Compiles;
    /// <summary>c4 control: line 13 still applies its first fix in pass 1.</summary>
    [Test] procedure ControlLineStillApplies;
    /// <summary>c3 pass 2 applies the deferred finding.</summary>
    [Test] procedure Pass2AppliesDeferred;
    /// <summary>c3 pass 2 output compiles.</summary>
    [Test] procedure Pass2Compiles;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  LINE_A = 12;
  LINE_B = 13;

procedure TDLFixOverlapDeferredTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('fixoverlap');
  var Pas: string:= TPath.Combine(FWork, 'ov.pas');
  TDLWorkDir.WriteAsciiCrlf(Pas, 'unit ov;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'uses'#13#10 +
    '  System.SysUtils;'#13#10#13#10 +
    'procedure Demo(P: Pointer; S: string; var R: Boolean);'#13#10'begin'#13#10 +
    '  R := ((UpperCase(S) = ''ABC''));'#13#10 +
    '  R := not not (P <> nil);'#13#10 +
    'end;'#13#10#13#10'end.'#13#10);
  FPass1:= TFix.Rows(TDLEngine.Run(['lint', '--file', Pas, '--fix', '--apply', '--no-compile-gate', '--no-backup', '--json'], FWork).StdOut);
  for var R: TFixRow in FPass1.Items do
  begin
    if (R.Line = LINE_A) and ((R.Rule = 'uppercase-compare') or (R.Rule = 'redundant-parentheses')) then
    begin
      Inc(FOnA);
      if R.Applied = ftTrue then
        Inc(FApplied);
      if (R.Deferred = ftTrue) and (R.Applied = ftFalse) then
      begin
        Inc(FDeferred);
        FDeferredRule:= R.Rule;
      end;
    end;
    if (R.Line = LINE_B) and (R.Applied = ftTrue) then
      Inc(FNn);
  end;
  var Lines1: TArray<string>:= TFile.ReadAllLines(Pas);
  FAfter1:= (if Length(Lines1) >= LINE_A then Lines1[LINE_A - 1] else '');
  FCompile1:= TFix.Compiles(FWork, 'ov.pas', '-M -Q', FCompile1Detail);
  if FDeferred = 1 then
  begin
    var P2: string:= TPath.Combine(FWork, 'again');
    TDirectory.CreateDirectory(P2);
    TFile.Copy(Pas, TPath.Combine(P2, 'ov.pas'), True);
    Pas:= TPath.Combine(P2, 'ov.pas');
    var R2: TFixRows:= TFix.Rows(TDLEngine.Run(['lint', '--file', Pas, '--fix', '--apply', '--no-compile-gate', '--no-backup', '--json'],
      FWork).StdOut);
    for var R: TFixRow in R2.Items do
      if (R.Rule = FDeferredRule) and (R.Applied = ftTrue) then
        Inc(FPass2Applied);
    var Lines2: TArray<string>:= TFile.ReadAllLines(Pas);
    FAfter2:= (if Length(Lines2) >= LINE_A then Lines2[LINE_A - 1] else '');
    FCompile2:= TFix.Compiles(P2, 'ov.pas', '-M -Q', FCompile2Detail);
  end;
end;

procedure TDLFixOverlapDeferredTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLFixOverlapDeferredTest.OneAppliedOneDeferred;
begin
  Assert.IsTrue((FOnA = 2) and (FApplied = 1) and (FDeferred = 1),
    Format('on line %d: %d findings, %d applied, %d deferred: %s', [LINE_A, FOnA, FApplied, FDeferred, FPass1.Summary]));
end;

procedure TDLFixOverlapDeferredTest.Pass1Compiles;
begin
  Assert.IsTrue(FCompile1, 'pass 1 output does not compile (''' + FAfter1 + '''): ' + FCompile1Detail);
end;

procedure TDLFixOverlapDeferredTest.ControlLineStillApplies;
begin
  Assert.AreEqual(1, FNn, 'line ' + IntToStr(LINE_B) + ' applied rows in pass 1');
end;

procedure TDLFixOverlapDeferredTest.Pass2AppliesDeferred;
begin
  Assert.AreEqual(1, FDeferred, 'positive control: exactly one deferred finding after pass 1');
  Assert.IsTrue(FPass2Applied >= 1, 'pass 2 applies the deferred ' + FDeferredRule + ' (''' + FAfter2 + ''')');
end;

procedure TDLFixOverlapDeferredTest.Pass2Compiles;
begin
  Assert.AreEqual(1, FDeferred, 'positive control: exactly one deferred finding after pass 1');
  Assert.IsTrue(FCompile2, 'pass 2 output does not compile: ' + FCompile2Detail);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixOverlapDeferredTest);

end.
