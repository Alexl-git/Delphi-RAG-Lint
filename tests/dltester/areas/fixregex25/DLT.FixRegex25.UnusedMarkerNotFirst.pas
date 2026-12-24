unit DLT.FixRegex25.UnusedMarkerNotFirst;

/// <summary>FIXREGEX25: `lint-all --fix` must not die with ERegularExpressionError on a review-marker-unused finding whose
/// dl:ok marker is not the FIRST comment of its line.</summary>
/// <remarks>Cause: FixUnusedMarker (DRagLint.Fix.Hygiene) read Groups[1] of a pattern that did not match (the first
/// comment `// note` is no marker); a failed match has only group 0, so indexing group 1 raised and lint-all --fix
/// ended with "FATAL: ERegularExpressionError: Index out of bounds (1)" -- in 2.3.0 and 2.4.0 alike (not a 2.4
/// regression). Fixtures: tests\fixtures\fixregex25\notfirst (marker after another comment: the fix must decline,
/// not crash) and control (marker first: the fix deletes it -- positive control, the fixer is live). Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One crash case and its positive control; each runs index + lint-all --fix (preview) on a scratch copy.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixRegex25Test = class
  public
    /// <summary>A marker behind another comment declines cleanly: no FATAL, no ERegularExpressionError, 0 certain fixes.</summary>
    [Test]
    procedure MarkerNotFirstCommentDeclines;
    /// <summary>Positive control: the same marker as the first comment is fixable (1 certain, a line replace), so the
    /// fixer ran and the decline above is the guard, not a dead path.</summary>
    [Test]
    procedure MarkerFirstCommentIsFixed;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURES = 'tests\fixtures\fixregex25';

{ Copies the fixture unit into a scratch dir, indexes it into a scratch DB and returns the text of lint-all --fix. }
function FixPreview(const pCase, pUnit: string): string;
begin
  var Work: string:= TDLWorkDir.New('fixregex25');
  try
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.CreateDirectory(Src);
    TFile.Copy(TDLPaths.Repo(TPath.Combine(TPath.Combine(FIXTURES, pCase), pUnit)), TPath.Combine(Src, pUnit), True);
    var Db: string:= TPath.Combine(Work, 'fx.sqlite');
    TDLEngine.Run(['index', Src, '--db', Db], Work);
    Result:= TDLEngine.Run(['lint-all', '--db', Db, '--fix'], Work).Both;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLFixRegex25Test.MarkerNotFirstCommentDeclines;
begin
  var Txt: string:= FixPreview('notfirst', 'RmuNotFirst.pas');
  Assert.IsFalse(Txt.Contains('FATAL'), 'lint-all --fix must not end FATAL: ' + Txt.Trim);
  Assert.IsFalse(Txt.Contains('ERegularExpressionError'), 'no unmatched-group exception: ' + Txt.Trim);
  Assert.IsTrue(Txt.Contains('fix: 0 certain'), 'the marker behind another comment is declined: ' + Txt.Trim);
end;

procedure TDLFixRegex25Test.MarkerFirstCommentIsFixed;
begin
  var Txt: string:= FixPreview('control', 'RmuCtl.pas');
  Assert.IsTrue(Txt.Contains('fix: 1 certain'), 'a marker that is the first comment is fixable: ' + Txt.Trim);
  Assert.IsTrue(Txt.Contains('replace L11:'), 'the fix replaces the trailing marker comment: ' + Txt.Trim);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLFixRegex25Test);

end.