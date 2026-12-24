unit DLT.Misc.ReviewMarkerE2e;

/// <summary>End-to-end contract of the dl:ok reviewed-marker through the CLI: hashless marker (honoured, stale),
/// wrong hash (finding returns), correct hash (clean), reformat survives, a real edit breaks the suppression,
/// and a comment-sensitive rule's marker is never called unused.</summary>
/// <remarks>Twin of tests\reviewmarker\run_review_marker_e2e.ps1 (12 checks -> 12 tests, same expectations).
/// Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_review_marker_e2e.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscReviewMarkerE2eTest = class
  strict private
    FWork: string;
    FSrc: string;
    FHash: string;
    procedure WriteFixture(const pExceptLine: string);
    function Rules: TArray<string>;
  public
    /// <summary>Makes the scratch folder and learns the correct hash from the hashless hint.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Baseline reports try-except-swallowed.</summary>
    [Test] procedure BaselineReports;
    /// <summary>A: a hashless marker suppresses.</summary>
    [Test] procedure HashlessSuppresses;
    /// <summary>A: a hashless marker reports stale.</summary>
    [Test] procedure HashlessReportsStale;
    /// <summary>A: the hint supplies the correct hash.</summary>
    [Test] procedure HintSuppliesHash;
    /// <summary>B: a wrong hash re-reports the finding.</summary>
    [Test] procedure WrongHashRereports;
    /// <summary>B: a wrong hash reports stale.</summary>
    [Test] procedure WrongHashStale;
    /// <summary>C: the correct hash suppresses.</summary>
    [Test] procedure CorrectHashSuppresses;
    /// <summary>C: the correct hash is silent.</summary>
    [Test] procedure CorrectHashSilent;
    /// <summary>D: survives reindent and recase.</summary>
    [Test] procedure SurvivesReformat;
    /// <summary>D: no false stale after the reformat.</summary>
    [Test] procedure NoFalseStaleAfterReformat;
    /// <summary>E: a real edit breaks the suppression.</summary>
    [Test] procedure RealEditBreaksSuppression;
    /// <summary>E: a real edit reports stale.</summary>
    [Test] procedure RealEditReportsStale;
    /// <summary>F: a comment-sensitive rule is not called unused.</summary>
    [Test] procedure CommentSensitiveNotUnused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Misc,
  DLT.WorkDir;

const
  RULE = 'try-except-swallowed';

procedure TDLMiscReviewMarkerE2eTest.WriteFixture(const pExceptLine: string);
begin
  TMisc.Put(FSrc, TMisc.Crlf(['unit MarkDemo;', '', 'interface', '', 'procedure Run;', '', 'implementation', '',
    'procedure Run;', 'begin', '  try', '    Beep;', pExceptLine, '  end;', 'end;', '', 'end.']));
end;

function TDLMiscReviewMarkerE2eTest.Rules: TArray<string>;
begin
  Result:= TMisc.LintRules(FSrc, FWork, []);
end;

procedure TDLMiscReviewMarkerE2eTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('markere2e');
  FSrc:= TPath.Combine(FWork, 'MarkDemo.pas');
  WriteFixture('  except // dl:ok try-except-swallowed');
  var HashM: TMatch:= TRegEx.Match(TDLEngine.Run(['lint', FSrc], FWork).Both, 'try-except-swallowed@([0-9a-f]{4})');
  FHash:= if HashM.Success then HashM.Groups[1].Value else '';  // no finding hash: the marker checks fail on ''
end;

procedure TDLMiscReviewMarkerE2eTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscReviewMarkerE2eTest.BaselineReports;
begin
  WriteFixture('  except');
  Assert.IsTrue(TMisc.Has(Rules, RULE), 'baseline reports try-except-swallowed');
end;

procedure TDLMiscReviewMarkerE2eTest.HashlessSuppresses;
begin
  WriteFixture('  except');
  Assert.IsTrue(TMisc.Has(Rules, RULE), 'control: the unmarked fixture reports the rule, so the suppression below is real');
  WriteFixture('  except // dl:ok try-except-swallowed');
  Assert.IsFalse(TMisc.Has(Rules, RULE), 'hashless marker suppresses');
end;

procedure TDLMiscReviewMarkerE2eTest.HashlessReportsStale;
begin
  WriteFixture('  except // dl:ok try-except-swallowed');
  Assert.IsTrue(TMisc.Has(Rules, 'review-marker-stale'), 'hashless marker reports stale');
end;

procedure TDLMiscReviewMarkerE2eTest.HintSuppliesHash;
begin
  Assert.IsTrue(TRegEx.IsMatch(FHash, '^[0-9a-f]{4}$'), 'hash from the hint: [' + FHash + ']');
end;

procedure TDLMiscReviewMarkerE2eTest.WrongHashRereports;
begin
  WriteFixture('  except // dl:ok try-except-swallowed@dead -- deliberately wrong');
  Assert.IsTrue(TMisc.Has(Rules, RULE), 'wrong hash re-reports the finding');
end;

procedure TDLMiscReviewMarkerE2eTest.WrongHashStale;
begin
  WriteFixture('  except // dl:ok try-except-swallowed@dead -- deliberately wrong');
  Assert.IsTrue(TMisc.Has(Rules, 'review-marker-stale'), 'wrong hash reports stale');
end;

procedure TDLMiscReviewMarkerE2eTest.CorrectHashSuppresses;
begin
  WriteFixture('  except');
  Assert.IsTrue(TMisc.Has(Rules, RULE), 'control: the unmarked fixture reports the rule, so the suppression below is real');
  WriteFixture('  except // dl:ok try-except-swallowed@' + FHash + ' -- rethrown by the caller');
  Assert.IsFalse(TMisc.Has(Rules, RULE), 'correct hash suppresses');
end;

procedure TDLMiscReviewMarkerE2eTest.CorrectHashSilent;
begin
  WriteFixture('  except');
  Assert.IsTrue(TMisc.Has(Rules, RULE), 'control: the unmarked fixture reports the rule, so the suppression below is real');
  WriteFixture('  except // dl:ok try-except-swallowed@dead -- deliberately wrong');
  Assert.IsTrue(TMisc.Has(Rules, 'review-marker-stale'), 'control: a wrong hash reports stale, so the silence below is real');
  WriteFixture('  except // dl:ok try-except-swallowed@' + FHash + ' -- rethrown by the caller');
  Assert.IsFalse(TMisc.Has(Rules, 'review-marker-stale'), 'correct hash is silent');
end;

procedure TDLMiscReviewMarkerE2eTest.SurvivesReformat;
begin
  WriteFixture('  except');
  Assert.IsTrue(TMisc.Has(Rules, RULE), 'control: the unmarked fixture reports the rule, so the suppression below is real');
  WriteFixture('      EXCEPT   // dl:ok try-except-swallowed@' + FHash + ' -- rethrown by the caller');
  Assert.IsFalse(TMisc.Has(Rules, RULE), 'survives reindent + recase');
end;

procedure TDLMiscReviewMarkerE2eTest.NoFalseStaleAfterReformat;
begin
  WriteFixture('  except');
  Assert.IsTrue(TMisc.Has(Rules, RULE), 'control: the unmarked fixture reports the rule, so the suppression below is real');
  WriteFixture('      EXCEPT   // dl:ok try-except-swallowed@' + FHash + ' -- rethrown by the caller');
  Assert.IsFalse(TMisc.Has(Rules, 'review-marker-stale'), 'no false stale after reformat');
end;

procedure TDLMiscReviewMarkerE2eTest.RealEditBreaksSuppression;
begin
  WriteFixture('  except on E: Exception do // dl:ok try-except-swallowed@' + FHash + ' -- rethrown by the caller');
  Assert.IsTrue(TMisc.Has(Rules, RULE), 'real edit breaks the suppression');
end;

procedure TDLMiscReviewMarkerE2eTest.RealEditReportsStale;
begin
  WriteFixture('  except on E: Exception do // dl:ok try-except-swallowed@' + FHash + ' -- rethrown by the caller');
  Assert.IsTrue(TMisc.Has(Rules, 'review-marker-stale'), 'real edit reports stale');
end;

procedure TDLMiscReviewMarkerE2eTest.CommentSensitiveNotUnused;
begin
  WriteFixture('  except // dl:ok empty-except@0000');
  Assert.IsFalse(TMisc.Has(Rules, 'review-marker-unused'), 'comment-sensitive rule not called unused');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscReviewMarkerE2eTest);

end.
