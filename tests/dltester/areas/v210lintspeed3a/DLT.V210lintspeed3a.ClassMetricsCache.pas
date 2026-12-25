unit DLT.V210lintspeed3a.ClassMetricsCache;

/// <summary>2.1 lane N25: TClassMetrics.Run reads each file's references once (with the type_use and call
/// subsets pre-filtered), walks each parsed tree for its defProc nodes once, and tests "is this ref inside one
/// of the class's own methods" by a binary search of sorted method ids. Pins that the per-class answers did not
/// move: the exact RFC, CBO, LCOM4 and middle-man findings of a fixture with four classes in one file and one
/// in a second file, and that a file-scoped run and a second run answer the same.</summary>
/// <remarks>Fixture tests\fixtures\v210\lintspeed3a, indexed once with no library. The pinned lines are the
/// output of the engine BEFORE N25 (82a8246b4, `lint-all` with thresholds 0 and --enable middle-man), but for the RFC of TBeta (2.8: calls without
/// parentheses count). A cache
/// shared wrongly between the classes of one file, or keyed so a class sees another file's refs, moves at least
/// one number. Category v210lintspeed3a.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Class-metric answers with the N25 per-file caches.</summary>
  [TestFixture]
  [Category('v210lintspeed3a')]
  TDLV210Lintspeed3aCacheTest = class
  strict private
    FDir: string;
    FDb : string;
  public
    /// <summary>Indexes the fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A whole-store run gives exactly the 14 pinned findings (rule, file, line, message).</summary>
    [Test] procedure WholeRunGivesThePinnedFindings;
    /// <summary>The union of one run per file equals the whole run, and a second whole run on the same store
    /// equals the first (the caches live for one run only).</summary>
    [Test] procedure FileRunsAndASecondRunAgree;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite,
  DRagLint.Lint.Config,
  DRagLint.Lint.ClassMetrics,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURE = 'tests\fixtures\v210\lintspeed3a';
  { the rules the test keeps; the others (fan-in, feature-envy ...) are not computed }
  KEPT: array[0..3] of string = ('high-response', 'high-coupling', 'low-cohesion', 'middle-man');
  { 82a8246b4 output, sorted ordinally }
  PINNED: array[0..13] of string = (
    'high-coupling|uLs3Metrics.pas|25|High CBO: TAlpha is coupled to 1 other classes (>0) -- consider reducing dependencies',
    'high-coupling|uLs3Metrics.pas|37|High CBO: TBeta is coupled to 2 other classes (>0) -- consider reducing dependencies',
    'high-coupling|uLs3Other.pas|12|High CBO: TGamma is coupled to 2 other classes (>0) -- consider reducing dependencies',
    'high-response|uLs3Metrics.pas|14|High RFC: THelperA has a response set of 2 (>0) -- many methods and calls to test/understand',
    'high-response|uLs3Metrics.pas|20|High RFC: THelperB has a response set of 1 (>0) -- many methods and calls to test/understand',
    'high-response|uLs3Metrics.pas|25|High RFC: TAlpha has a response set of 6 (>0) -- many methods and calls to test/understand',
    'high-response|uLs3Metrics.pas|37|High RFC: TBeta has a response set of 8 (>0) -- many methods and calls to test/understand',  { 2.8: Result:= FImpl.Value is a call as well }
    'high-response|uLs3Other.pas|12|High RFC: TGamma has a response set of 4 (>0) -- many methods and calls to test/understand',
    'low-cohesion|uLs3Metrics.pas|14|Low cohesion: THelperA has LCOM4=2 (>0) -- the class may combine unrelated responsibilities; consider splitting',
    'low-cohesion|uLs3Metrics.pas|20|Low cohesion: THelperB has LCOM4=1 (>0) -- the class may combine unrelated responsibilities; consider splitting',
    'low-cohesion|uLs3Metrics.pas|25|Low cohesion: TAlpha has LCOM4=2 (>0) -- the class may combine unrelated responsibilities; consider splitting',
    'low-cohesion|uLs3Metrics.pas|37|Low cohesion: TBeta has LCOM4=2 (>0) -- the class may combine unrelated responsibilities; consider splitting',
    'low-cohesion|uLs3Other.pas|12|Low cohesion: TGamma has LCOM4=2 (>0) -- the class may combine unrelated responsibilities; consider splitting',
    'middle-man|uLs3Metrics.pas|37|Middle man: TBeta forwards 3 of 4 methods to field ''FImpl'' -- consider removing the middle man (inline the delegate or expose it).');

/// <summary>The config of the pinned run: thresholds 0 for RFC, CBO and LCOM4.</summary>
/// <returns>A config with those three thresholds.</returns>
function ZeroConfig: TLintConfig;
begin
  Result:= Default(TLintConfig);
  Result.SetThresholdPair('high-response', 0);
  Result.SetThresholdPair('high-coupling', 0);
  Result.SetThresholdPair('low-cohesion', 0);
end;

/// <summary>One TClassMetrics.Run, as sorted 'rule|file|line|message' lines.</summary>
/// <param name="pStore">The fixture store.</param>
/// <param name="pFileId">0 for the whole store, else the one file.</param>
/// <returns>The lines, sorted ordinally.</returns>
function RunLines(const pStore: ISymbolStore; pFileId: Int64): TArray<string>;
begin
  var LFindings: TArray<TLintFinding>:= TClassMetrics.Run(pStore, ZeroConfig, '', pFileId,
    function(pId: string): Boolean
    begin
      Result:= False;
      for var LK: string in KEPT do
        if LK = pId then Exit(True);
    end);
  Result:= nil;
  for var LF: TLintFinding in LFindings do
    Result:= Result + [Format('%s|%s|%d|%s', [LF.RuleId, ExtractFileName(LF.FilePath), LF.StartLine, LF.Message])];
  TArray.Sort<string>(Result, TStringComparer.Ordinal);
end;

procedure TDLV210Lintspeed3aCacheTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v210lintspeed3a-cache');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), TPath.Combine(FDir, 'fx'));
  FDb:= TPath.Combine(FDir, 'fx.sqlite');
  var LRun: TDLRunResult:= TDLEngine.Run(['index', TPath.Combine(FDir, 'fx'), '--db', FDb, '--library-db', 'none'], FDir);
  Assert.IsTrue(TFile.Exists(FDb), 'index built no DB: ' + LRun.Both);
end;

procedure TDLV210Lintspeed3aCacheTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV210Lintspeed3aCacheTest.WholeRunGivesThePinnedFindings;
begin
  var LStore: ISymbolStore:= TSQLiteSymbolStore.Create(FDb, True);
  var LGot: TArray<string>:= RunLines(LStore, 0);
  Assert.AreEqual(string.Join(#10, PINNED), string.Join(#10, LGot), 'class-metric findings of the fixture');
end;

procedure TDLV210Lintspeed3aCacheTest.FileRunsAndASecondRunAgree;
begin
  var LStore: ISymbolStore:= TSQLiteSymbolStore.Create(FDb, True);
  var LWhole: TArray<string>:= RunLines(LStore, 0);
  var LFiles: TArray<Int64>:= LStore.GetAllFileIds;
  Assert.AreEqual(2, Integer(Length(LFiles)), 'positive control: two fixture files');
  var LUnion: TArray<string>:= nil;
  for var LFid: Int64 in LFiles do
    LUnion:= LUnion + RunLines(LStore, LFid);
  TArray.Sort<string>(LUnion, TStringComparer.Ordinal);
  Assert.AreEqual(string.Join(#10, LWhole), string.Join(#10, LUnion), 'one run per file = the whole run');
  Assert.AreEqual(string.Join(#10, LWhole), string.Join(#10, RunLines(LStore, 0)), 'second whole run = the first');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210Lintspeed3aCacheTest);

end.
