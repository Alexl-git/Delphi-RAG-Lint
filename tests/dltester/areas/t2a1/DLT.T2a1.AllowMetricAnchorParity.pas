unit DLT.T2a1.AllowMetricAnchorParity;

/// <summary>`allow` accepts a metric-rule marker exactly where `lint` anchors the finding (stale multi-rule marker,
/// multi-line header, nested routine), a batch of allows on a wrapped statement keeps both markers, and
/// `lint-all --file` is refused rather than ignored.</summary>
/// <remarks>Twin of tests\autotest\run_allow_metric_anchor_parity.ps1 (22 checks -> 22 tests, same expectations).
/// The stateful steps (allow, re-lint) run once in the fixture set-up; each test reads one captured result.
/// Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_allow_metric_anchor_parity.ps1 twin.</summary>
  [TestFixture]  // dl:ok god-class@0c4a -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: one [Test] method per scenario of the area and the fields are the shared run state (fixture tree, engine result, counters) every scenario reads; splitting would copy the setup into several fixtures and detach the scenarios from the twinned runner they mirror
  [Category('t2a1')]
  TDLT2a1AllowMetricAnchorParityTest = class
  strict private
    FWork: string;
    FLong1, FLong2, FMany, FInner: Integer;
    F1: TDLFindings;
    FAllowLong1, FAllowMany, FAllowInner: Integer;
    FAllowLong1Out: string;
    FHdrLine: string;
    F5: TDLFindings;
    FLintAllFileExit: Integer;
    FLintAllFileText: string;
    FLintAllPlainText: string;
    FB12Pre: TDLFindings;
    FB12Post: TDLFindings;
    FA8Exit, FA7Exit: Integer;
    FA7Out: string;
    procedure BuildFixture(const pPas: string);
  public
    /// <summary>Builds the fixture and runs every stateful step once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>1 method-too-long fires on LongTwo (positive control).</summary>
    [Test] procedure KnownFiringLongTwo;
    /// <summary>1 too-many-locals fires on the multi-line header.</summary>
    [Test] procedure KnownFiringManyLocals;
    /// <summary>1 cyclomatic-complexity fires on nested Inner.</summary>
    [Test] procedure KnownFiringInner;
    /// <summary>1 review-marker-stale fires on LongOne and names the remedy.</summary>
    [Test] procedure StaleHintNamesRemedy;
    /// <summary>2 allow exits 0 (B-10).</summary>
    [Test] procedure B10AllowExitsZero;
    /// <summary>2 exactly one method-too-long marker, re-hashed in place.</summary>
    [Test] procedure B10OneMarkerRehashed;
    /// <summary>3 allow exits 0 (multi-line header).</summary>
    [Test] procedure B11MultilineAllowExitsZero;
    /// <summary>4 allow exits 0 (nested routine).</summary>
    [Test] procedure B11NestedAllowExitsZero;
    /// <summary>5 LongOne method-too-long suppressed.</summary>
    [Test] procedure LongOneSuppressed;
    /// <summary>5 LongOne review-marker-stale gone.</summary>
    [Test] procedure LongOneStaleGone;
    /// <summary>5 ManyLocals too-many-locals suppressed.</summary>
    [Test] procedure ManyLocalsSuppressed;
    /// <summary>5 Inner cyclomatic-complexity suppressed.</summary>
    [Test] procedure InnerSuppressed;
    /// <summary>5 LongTwo method-too-long STILL reported.</summary>
    [Test] procedure LongTwoStillReported;
    /// <summary>5 no review-marker-stale anywhere.</summary>
    [Test] procedure NoStaleAnywhere;
    /// <summary>6 lint-all --file exits 2 naming --file.</summary>
    [Test] procedure LintAllFileRefused;
    /// <summary>6 control: lint-all without --file prints no --file refusal.</summary>
    [Test] procedure LintAllWithoutFileNoRefusal;
    /// <summary>7 precondition: large-magic-number fires on 7, 8 and 9.</summary>
    [Test] procedure B12Precondition;
    /// <summary>7 both allows exit 0.</summary>
    [Test] procedure B12BothAllowsExitZero;
    /// <summary>7 allow 7 superseded nothing.</summary>
    [Test] procedure B12SupersededNothing;
    /// <summary>7 line 7 suppressed.</summary>
    [Test] procedure B12Line7Suppressed;
    /// <summary>7 line 8 suppressed (its marker survived).</summary>
    [Test] procedure B12Line8Suppressed;
    /// <summary>7 line 9 STILL reported (positive control).</summary>
    [Test] procedure B12Line9StillReported;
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

procedure TDLT2a1AllowMetricAnchorParityTest.BuildFixture(const pPas: string);
begin
  var L: TStringList:= TStringList.Create;
  try
    L.AddStrings(['unit uAllowParity;', '', 'interface', '', 'implementation', '']);
    for var I: Integer:= 1 to 210 do  // dl:ok large-magic-number@d302, magic-literal@d302 -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
      L.AddStrings(['procedure Fill' + IntToStr(I) + '(A: Integer);', 'var X, Y: Integer;', 'begin', '  X:= A; Y:= X;', '  if Y > 0 then X:= 0;', 'end;', '']);
    // LongOne: an existing multi-rule marker whose method-too-long hash is stale; LongTwo: positive control, never allowed
    for var K: Integer:= 1 to 2 do
    begin
      L.Add('procedure ' + (if K = 1 then 'LongOne;  // dl:ok method-too-long@a1d0, deep-nesting@a1d0' else 'LongTwo;'));
      if K = 1 then FLong1:= L.Count else FLong2:= L.Count;
      L.AddStrings(['var X: Integer;', 'begin', '  X:= 0;']);
      for var J: Integer:= 1 to 260 do  // dl:ok large-magic-number@47f2, magic-literal@47f2 -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
        L.Add('  X:= X + 1;');
      L.AddStrings(['end;', '']);
    end;
    L.Add('procedure ManyLocals(');
    FMany:= L.Count;
    L.AddStrings(['  A: Integer);', 'var L01, L02, L03, L04, L05, L06, L07, L08, L09, L10, L11, L12, L13,',
      '    L14, L15, L16, L17, L18, L19, L20, L21, L22, L23, L24, L25, L26: Integer;', 'begin', '  L01:= A;', 'end;', '']);
    L.AddStrings(['procedure Outer;', '  procedure Inner(A: Integer);']);
    FInner:= L.Count;
    L.Add('  begin');
    for var K: Integer:= 1 to 32 do  // dl:ok magic-literal@75ee -- REVIEWED 2026-12-03 DTEST2a: expected line number / count of the twinned check, same literal as the old runner
      L.Add('    if A = ' + IntToStr(K) + ' then A:= 0;');
    L.AddStrings(['  end;', 'begin', '  Inner(0);', 'end;', '', 'end.']);
    TT2a1.PutLines(pPas, L.ToStringArray);
  finally
    L.Free;
  end;
end;

procedure TDLT2a1AllowMetricAnchorParityTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1allowparity');
  var Pas: string:= TPath.Combine(FWork, 'uAllowParity.pas');
  BuildFixture(Pas);
  F1:= TT2a1.LintJson(Pas, FWork, []);
  var AL1: TDLRunResult:= TDLEngine.Run(['allow', Pas, '--fix-line', IntToStr(FLong1), '--fix-rule', 'method-too-long', '--apply'], FWork);
  FAllowLong1Out:= AL1.Both;
  FAllowLong1:= AL1.ExitCode;
  FHdrLine:= TT2a1.GetLines(Pas)[FLong1 - 1];
  FAllowMany:= TDLEngine.Run(['allow', Pas, '--fix-line', IntToStr(FMany), '--fix-rule', 'too-many-locals', '--apply'], FWork).ExitCode;
  FAllowInner:= TDLEngine.Run(['allow', Pas, '--fix-line', IntToStr(FInner), '--fix-rule', 'cyclomatic-complexity', '--apply'], FWork).ExitCode;
  F5:= TT2a1.LintJson(Pas, FWork, []);
  var NoDb: string:= TPath.Combine(FWork, 'none.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['lint-all', '--db', NoDb, '--file', Pas], FWork);
  FLintAllFileExit:= R.ExitCode;
  FLintAllFileText:= R.Both;
  FLintAllPlainText:= TDLEngine.Run(['lint-all', '--db', NoDb], FWork).Both;
  // B-12: a batch must not delete a continuation line's OWN marker
  var B12: string:= TPath.Combine(FWork, 'uB12.pas');
  TT2a1.PutLines(B12, ['unit uB12;', 'interface', 'procedure P(var X: Integer);', 'implementation',
    'procedure P(var X: Integer);', 'begin', '  X:= X + 4711 +', '    9876;', '  X:= X + 5555;', 'end;', 'end.']);
  FB12Pre:= TT2a1.LintJson(B12, FWork, ['--enable', 'large-magic-number']);
  var A8: TDLRunResult:= TDLEngine.Run(['allow', B12, '--fix-line', '8', '--fix-rule', 'large-magic-number', '--apply'], FWork);
  var A7: TDLRunResult:= TDLEngine.Run(['allow', B12, '--fix-line', '7', '--fix-rule', 'large-magic-number', '--apply'], FWork);
  FA8Exit:= A8.ExitCode;
  FA7Exit:= A7.ExitCode;
  FA7Out:= A7.Both;
  FB12Post:= TT2a1.LintJson(B12, FWork, ['--enable', 'large-magic-number']);
end;

procedure TDLT2a1AllowMetricAnchorParityTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AllowMetricAnchorParityTest.KnownFiringLongTwo;
begin
  Assert.IsTrue(F1.Has('method-too-long', FLong2), 'method-too-long fires on LongTwo:' + IntToStr(FLong2) + ' (positive control)');
end;

procedure TDLT2a1AllowMetricAnchorParityTest.KnownFiringManyLocals;
begin
  Assert.IsTrue(F1.Has('too-many-locals', FMany), 'too-many-locals fires on the multi-line header ManyLocals:' + IntToStr(FMany));
end;

procedure TDLT2a1AllowMetricAnchorParityTest.KnownFiringInner;
begin
  Assert.IsTrue(F1.Has('cyclomatic-complexity', FInner), 'cyclomatic-complexity fires on nested Inner:' + IntToStr(FInner));
end;

procedure TDLT2a1AllowMetricAnchorParityTest.StaleHintNamesRemedy;
begin
  var N: Integer:= 0;
  var Ok: Boolean:= False;
  for var F: TDLFinding in F1.Items do
    if (F.Rule = 'review-marker-stale') and (F.StartLine = FLong1) then
    begin
      Inc(N);
      Ok:= TRegEx.IsMatch(F.Message, 'allow --fix-line ' + IntToStr(FLong1) + ' --fix-rule method-too-long');
    end;
  Assert.IsTrue((N = 1) and Ok, 'review-marker-stale fires on LongOne:' + IntToStr(FLong1) + ' and names the remedy; n=' + IntToStr(N));
end;

procedure TDLT2a1AllowMetricAnchorParityTest.B10AllowExitsZero;
begin
  Assert.AreEqual(0, FAllowLong1, 'allow exits 0: ' + FAllowLong1Out);
end;

procedure TDLT2a1AllowMetricAnchorParityTest.B10OneMarkerRehashed;
begin
  Assert.IsTrue((TRegEx.Matches(FHdrLine, 'method-too-long@').Count = 1) and not FHdrLine.Contains('method-too-long@a1d0'),
    'exactly one method-too-long marker, re-hashed in place: ' + FHdrLine);
end;

procedure TDLT2a1AllowMetricAnchorParityTest.B11MultilineAllowExitsZero;
begin
  Assert.AreEqual(0, FAllowMany, 'allow exits 0 (multi-line header)');
end;

procedure TDLT2a1AllowMetricAnchorParityTest.B11NestedAllowExitsZero;
begin
  Assert.AreEqual(0, FAllowInner, 'allow exits 0 (nested routine)');
end;

procedure TDLT2a1AllowMetricAnchorParityTest.LongOneSuppressed;
begin
  Assert.IsTrue(F1.Has('method-too-long', FLong2), 'control: the rule fires on LongTwo before any allow, so the silence below is real');
  Assert.IsFalse(F5.Has('method-too-long', FLong1), 'LongOne method-too-long suppressed');
end;

procedure TDLT2a1AllowMetricAnchorParityTest.LongOneStaleGone;
begin
  Assert.IsTrue(F1.Has('review-marker-stale', FLong1), 'control: the stale marker is reported before the allow, so its absence below is real');
  Assert.IsFalse(F5.Has('review-marker-stale', FLong1), 'LongOne review-marker-stale gone');
end;

procedure TDLT2a1AllowMetricAnchorParityTest.ManyLocalsSuppressed;
begin
  Assert.IsTrue(F1.Has('too-many-locals', FMany), 'control: the rule fires before the allow, so the silence below is real');
  Assert.IsFalse(F5.Has('too-many-locals', FMany), 'ManyLocals too-many-locals suppressed');
end;

procedure TDLT2a1AllowMetricAnchorParityTest.InnerSuppressed;
begin
  Assert.IsTrue(F1.Has('cyclomatic-complexity', FInner), 'control: the rule fires before the allow, so the silence below is real');
  Assert.IsFalse(F5.Has('cyclomatic-complexity', FInner), 'Inner cyclomatic-complexity suppressed');
end;

procedure TDLT2a1AllowMetricAnchorParityTest.LongTwoStillReported;
begin
  Assert.IsTrue(F5.Has('method-too-long', FLong2), 'LongTwo method-too-long STILL reported');
end;

procedure TDLT2a1AllowMetricAnchorParityTest.NoStaleAnywhere;
begin
  Assert.IsTrue(F1.CountOf('review-marker-stale') > 0, 'control: a stale marker is reported before the allow, so the 0 below is real');
  Assert.AreEqual(0, F5.CountOf('review-marker-stale'), 'no review-marker-stale anywhere');
end;

procedure TDLT2a1AllowMetricAnchorParityTest.LintAllFileRefused;
begin
  Assert.IsTrue((FLintAllFileExit = 2) and FLintAllFileText.Contains('lint-all does not take --file'), 'lint-all --file exits 2 naming --file; exit=' + IntToStr(FLintAllFileExit) + ' ' + FLintAllFileText);
end;

procedure TDLT2a1AllowMetricAnchorParityTest.LintAllWithoutFileNoRefusal;
begin
  Assert.IsFalse(FLintAllPlainText.Contains('does not take --file'), 'control: lint-all without --file does not print the --file refusal: ' + FLintAllPlainText);
end;

procedure TDLT2a1AllowMetricAnchorParityTest.B12Precondition;
begin
  Assert.IsTrue(FB12Pre.Has('large-magic-number', 7) and FB12Pre.Has('large-magic-number', 8) and FB12Pre.Has('large-magic-number', 9),
    'precondition: large-magic-number fires on 7, 8 and 9; ' + FB12Pre.Summary);
end;

procedure TDLT2a1AllowMetricAnchorParityTest.B12BothAllowsExitZero;
begin
  Assert.IsTrue((FA8Exit = 0) and (FA7Exit = 0), 'both allows exit 0');
end;

procedure TDLT2a1AllowMetricAnchorParityTest.B12SupersededNothing;
begin
  Assert.IsFalse(FA7Out.Contains('superseded'), 'allow 7 superseded nothing: ' + FA7Out);
end;

procedure TDLT2a1AllowMetricAnchorParityTest.B12Line7Suppressed;
begin
  Assert.IsTrue(FB12Pre.Has('large-magic-number', 7), 'control: line 7 reported before the allow, so the silence below is real');
  Assert.IsFalse(FB12Post.Has('large-magic-number', 7), 'line 7 suppressed');
end;

procedure TDLT2a1AllowMetricAnchorParityTest.B12Line8Suppressed;
begin
  Assert.IsTrue(FB12Pre.Has('large-magic-number', 8), 'control: line 8 reported before the allow, so the silence below is real');
  Assert.IsFalse(FB12Post.Has('large-magic-number', 8), 'line 8 suppressed (its marker survived)');
end;

procedure TDLT2a1AllowMetricAnchorParityTest.B12Line9StillReported;
begin
  Assert.IsTrue(FB12Post.Has('large-magic-number', 9), 'line 9 STILL reported (positive control)');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AllowMetricAnchorParityTest);

end.
