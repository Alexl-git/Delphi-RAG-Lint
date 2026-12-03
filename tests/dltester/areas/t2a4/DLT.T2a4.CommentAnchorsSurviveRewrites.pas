unit DLT.T2a4.CommentAnchorsSurviveRewrites;

/// <summary>No engine rewrite path may delete a `// dl:bk<N>` bookmark or copy a `dl:` marker's text into generated
/// documentation: A) `lint-all --fix --apply` (unused-local) keeps the bookmark; B) `document --apply` skips dl: markers
/// when harvesting, inserts the block above them, and the marker text exists exactly once.</summary>
/// <remarks>Twin of tests\autotest\run_comment_anchors_survive_rewrites.ps1 (6 checks -> 6 tests, same expectations).
/// Arm B runs the `document` verb in a SPAWNED engine process (TFX.Document: the in-process verb caches across --db, a
/// known engine defect). Category t2a4.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_comment_anchors_survive_rewrites.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a4')]
  TDLT2a4CommentAnchorsSurviveRewritesTest = class
  strict private
    FWork: string;
    FOutA: string;
    FOutB: string;
    function NewFixture(const pName: string; const pUnit: array of string): string;
  public
    /// <summary>Builds both fixtures and runs both rewrites once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A POSITIVE CONTROL: the fix ran (unused local gone).</summary>
    [Test] procedure UnusedLocalFixRan;
    /// <summary>A: bookmark dl:bk7 survives the unused-local fix.</summary>
    [Test] procedure BookmarkSurvivesFix;
    /// <summary>B POSITIVE CONTROL: a doc block was generated.</summary>
    [Test] procedure DocBlockGenerated;
    /// <summary>B: no summary carries marker prose.</summary>
    [Test] procedure NoSummaryCarriesMarker;
    /// <summary>B: the doc block sits ABOVE the marker, the marker adjacent to the method.</summary>
    [Test] procedure DocBlockAboveMarker;
    /// <summary>B: the marker text appears exactly once.</summary>
    [Test] procedure MarkerTextOnce;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.FX,
  DLT.WorkDir,
  DLT.T2a4.Common;

function TDLT2a4CommentAnchorsSurviveRewritesTest.NewFixture(const pName: string; const pUnit: array of string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TT2a.Put(TPath.Combine(Result, 'Fx.pas'), pUnit);
  TT2a.Put(TPath.Combine(Result, 'P.dpr'), ['program P;', 'uses', '  Fx in ''Fx.pas'';', 'begin', 'end.']);
  TDLEngine.Run(['index', Result, '--db', TPath.Combine(Result, 'x.sqlite')], FWork);
end;

procedure TDLT2a4CommentAnchorsSurviveRewritesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('anchors');
  var DA: string:= NewFixture('a', ['unit Fx;', 'interface', 'type', '  TFx = class(TObject)', '  public', '    procedure Run;', '  end;',
    'implementation', 'procedure TFx.Run;', 'var', '  Unused: Integer; // dl:bk7 keep me', 'begin', '  // body', 'end;', 'end.']);
  // BK-GATE B23: a fix on a loose dir index needs --no-compile-gate
  TDLEngine.Run(['lint-all', '--db', TPath.Combine(DA, 'x.sqlite'), '--fix', '--apply', '--no-compile-gate'], FWork);
  FOutA:= TFile.ReadAllText(TPath.Combine(DA, 'Fx.pas'));
  var DB: string:= NewFixture('b', ['unit Fx;', 'interface', 'type', '  TFx = class(TObject)', '  public',
    '    // dl:ok magic-literal@abc123 -- marker before method', '    procedure Run(aValue: Integer);', '  end;', 'implementation',
    'procedure TFx.Run(aValue: Integer);', 'begin', '  if aValue < 0 then', '    raise Exception.Create(''x'');', 'end;', 'end.']);
  TFX.Document(['document', '--unit', TPath.Combine(DB, 'Fx.pas'), '--apply', '--no-backup', '--db', TPath.Combine(DB, 'x.sqlite')], FWork);
  FOutB:= TFile.ReadAllText(TPath.Combine(DB, 'Fx.pas'));
end;

procedure TDLT2a4CommentAnchorsSurviveRewritesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a4CommentAnchorsSurviveRewritesTest.UnusedLocalFixRan;
begin
  Assert.IsFalse(FOutA.Contains('Unused: Integer'), 'the unused local is still there: ' + FOutA);
end;

procedure TDLT2a4CommentAnchorsSurviveRewritesTest.BookmarkSurvivesFix;
begin
  Assert.IsTrue(FOutA.Contains('dl:bk7'), 'bookmark deleted: ' + FOutA);
end;

procedure TDLT2a4CommentAnchorsSurviveRewritesTest.DocBlockGenerated;
begin
  Assert.IsTrue(TRegEx.IsMatch(FOutB, '///\s*<param'), 'no doc block: ' + FOutB);
end;

procedure TDLT2a4CommentAnchorsSurviveRewritesTest.NoSummaryCarriesMarker;
begin
  Assert.IsFalse(TRegEx.IsMatch(FOutB, '(?s)<summary>[^<]*marker before'), 'summary carries marker prose: ' + FOutB);
end;

procedure TDLT2a4CommentAnchorsSurviveRewritesTest.DocBlockAboveMarker;
begin
  Assert.IsTrue(TRegEx.IsMatch(FOutB, '(?s)///[^\r\n]*\r\n(\s*///[^\r\n]*\r\n)*\s*// dl:ok[^\r\n]*\r\n\s*procedure Run'), 'order: ' + FOutB);
end;

procedure TDLT2a4CommentAnchorsSurviveRewritesTest.MarkerTextOnce;
begin
  Assert.AreEqual(1, TRegEx.Matches(FOutB, 'marker before').Count, 'count of marker text');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a4CommentAnchorsSurviveRewritesTest);

end.
