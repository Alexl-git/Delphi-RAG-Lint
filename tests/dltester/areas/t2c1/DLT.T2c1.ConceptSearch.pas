unit DLT.T2c1.ConceptSearch;

/// <summary>Acceptance test of `query --concept` (ranked BM25 concept search over identifier words and doc-comment
/// prose): ranking, remarks-only words, exact identifiers, --kind, the JSON shape and the text header, a no-hit
/// control, incremental add / remove / doc-edit reindexing, and the degrade-to-exit-3 path on an index without
/// the concept-search tables plus its backfill.</summary>
/// <remarks>Twin of tests\autotest\run_concept_search.ps1 (26 Checks -> 26 tests, same expectations). The
/// scenario is stateful (edit, reindex, drop tables, backfill), so SetupFixture runs it once in order and records
/// one named outcome per Check; each test asserts one outcome. Two Checks of the runner were precedence-broken
/// (`Check name (a) -and (b)` passes only (a)); the twin asserts the intended full condition. The tables are
/// dropped in Delphi through the staged sqlite3.dll (DropConceptTables, the port of the runner's concept_search_drop_tables.ps1: the same statements, the same two guards). The fixture is
/// tests\fixtures\concept-search copied to scratch; no real project DB is opened. Category t2c1.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>run_concept_search.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@a912 -- REVIEWED 2026-12-04 DLINT: DUnitX fixture: the response set is the sum of the scenario bodies, each a short arrange/run/assert over the same helpers; the fixture mirrors one twinned runner, splitting it would only spread one scenario list over several classes
  [Category('t2c1')]
  TDLT2cConceptSearchTest = class
  strict private
    FWork: string;
    FFx: string;
    FDb: string;
    FOk: TDictionary<string, Boolean>;
    FWhy: TDictionary<string, string>;
    procedure Rec(const pName: string; pOk: Boolean; const pWhy: string = '');
    procedure Expect(const pName: string);
  public
    /// <summary>Runs the whole scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the records and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>selftest ident-words: exit 0, IDENTWORDS-OK.</summary>
    [Test] procedure SelftestIdentWords;
    /// <summary>Control: the fixture index exits 0.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>"apply row changes": exit 0 and rank 1 is ApplyRowDelta.</summary>
    [Test] procedure ApplyRowChangesRankOne;
    /// <summary>"delta pipe": TDeltaPipe in the top 3.</summary>
    [Test] procedure DeltaPipeTopThree;
    /// <summary>"lantern" (a remarks-only word) hits ApplyRowDelta.</summary>
    [Test] procedure LanternHitsRemarksOnlyWord;
    /// <summary>"lantern": the matched column list names remarks.</summary>
    [Test] procedure LanternMatchedNamesRemarks;
    /// <summary>"ApplyRowDelta" (exact identifier): rank 1 is ApplyRowDelta.</summary>
    [Test] procedure ExactIdentifierRankOne;
    /// <summary>Control: unfiltered "delta pipe" returns a non-class kind too.</summary>
    [Test] procedure ControlUnfilteredHasNonClassKind;
    /// <summary>--kind class: hits exist and every hit is a class.</summary>
    [Test] procedure KindClassFilters;
    /// <summary>--json shape: query / count / allTermsCount / hits[rank, qname, kind, file, line, score, matched, allTerms].</summary>
    [Test] procedure JsonShape;
    /// <summary>Text output: the "concept ...: N hit(s) (M match every word)" header and an ApplyRowDelta row.</summary>
    [Test] procedure TextOutputHeader;
    /// <summary>Control for no-hit: "apply row changes" found hits on this same DB.</summary>
    [Test] procedure ControlNoHitHasPositive;
    /// <summary>"zebra quantum": 0 hits, exit 1.</summary>
    [Test] procedure NoHitIsExitOne;
    /// <summary>Control: before the edit "quokka whiskers" has no hit.</summary>
    [Test] procedure ControlBeforeAddNoHit;
    /// <summary>Incremental add: reindex finds PolishWhiskers by its doc words.</summary>
    [Test] procedure IncrementalAddByDocWords;
    /// <summary>Incremental add: found by identifier too.</summary>
    [Test] procedure IncrementalAddByIdentifier;
    /// <summary>Incremental remove: reindex leaves no ghost (doc words and identifier).</summary>
    [Test] procedure IncrementalRemoveLeavesNoGhost;
    /// <summary>Control: "lantern" found before the doc edit.</summary>
    [Test] procedure ControlLanternBeforeDocEdit;
    /// <summary>Doc edit: the old word "lantern" is gone.</summary>
    [Test] procedure DocEditOldWordGone;
    /// <summary>Doc edit: the new word "pelican" finds ApplyRowDelta.</summary>
    [Test] procedure DocEditNewWordFound;
    /// <summary>Control: the query works before dropping the tables.</summary>
    [Test] procedure ControlWorksBeforeDrop;
    /// <summary>The helper drops symbol_search, symbol_search_fts and their triggers.</summary>
    [Test] procedure DropTablesHelper;
    /// <summary>Tables dropped: the query exits 3 with the one-line note, no crash.</summary>
    [Test] procedure DroppedTablesExitThree;
    /// <summary>Backfill: index after the drop exits 0.</summary>
    [Test] procedure BackfillIndexExitsZero;
    /// <summary>Backfill: same rank-1 answer as before the drop.</summary>
    [Test] procedure BackfillSameAnswer;
    /// <summary>Backfill: the index run re-parsed 0 files (skipped equals Files, greater than 0).</summary>
    [Test] procedure BackfillReparsedNothing;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Paths,
  DLT.T4fs1.Sqlite,
  DLT.WorkDir;

const
  EXIT_NO_CONCEPT_TABLES = 3;

{ Port of concept_search_drop_tables.ps1: drops the concept-search triggers and tables of a SCRATCH index DB through the staged sqlite3.dll.
  False (the runner's exit 2) when symbol_search_fts was absent before the drop, so that a drop of nothing cannot make the degrade check vacuous;
  False (exit 1) when anything named symbol_search% is left. }
function DropConceptTables(const pDb: string; out pDetail: string): Boolean;
begin
  if TT4fSqlite.Scalar(pDb, 'SELECT count(*) FROM sqlite_master WHERE name = ''symbol_search_fts''') = '0' then
  begin
    pDetail:= 'NOTHING-TO-DROP: symbol_search_fts absent before the drop';
    Exit(False);
  end;
  var Names: TArray<string>:= TT4fSqlite.Scalar(pDb, 'SELECT group_concat(name, ''|'') FROM sqlite_master WHERE type = ''trigger'' AND name LIKE ''symbol_search%''').Split(['|'], TStringSplitOptions.ExcludeEmpty);
  for var N: string in Names do
    TT4fSqlite.Exec(pDb, 'DROP TRIGGER IF EXISTS "' + N + '"');
  TT4fSqlite.Exec(pDb, 'DROP TABLE IF EXISTS symbol_search_fts; DROP TABLE IF EXISTS symbol_search');
  var Left: string:= TT4fSqlite.Scalar(pDb, 'SELECT group_concat(name, '','') FROM sqlite_master WHERE name LIKE ''symbol_search%''');
  pDetail:= Format('DROPPED triggers=%d left=%s', [Length(Names), Left]);
  Result:= Left = '';
end;
type
  TConceptRes = record
    ExitCode: Integer;
    Err: string;
    Root: TJSONObject;
    function Hits: TJSONArray;
    function Qn(pI: Integer): string;
    function HasQ(const pSuffix: string; pTop: Integer = 100): Boolean;
    function Brief: string;
  end;

function TConceptRes.Hits: TJSONArray;
begin
  Result:= nil;
  if Root <> nil then
    Result:= Root.GetValue('hits') as TJSONArray;
end;

function TConceptRes.Qn(pI: Integer): string;
begin
  Result:= '';
  var H: TJSONArray:= Hits;
  if (H <> nil) and (H.Count > pI) then
    Result:= (H.Items[pI] as TJSONObject).GetValue<string>('qname');
end;

function TConceptRes.HasQ(const pSuffix: string; pTop: Integer): Boolean;
begin
  Result:= False;
  var H: TJSONArray:= Hits;
  if H = nil then
    Exit;
  for var I: Integer:= 0 to H.Count - 1 do
    if (I < pTop) and Qn(I).EndsWith(pSuffix) then
      Exit(True);
end;

function TConceptRes.Brief: string;
begin
  Result:= Format('exit=%d top=%s err=%s', [ExitCode, Qn(0), (Err + #10).Split([#10])[0]]);
end;

procedure TDLT2cConceptSearchTest.Rec(const pName: string; pOk: Boolean; const pWhy: string);
begin
  FOk.AddOrSetValue(pName, pOk);
  FWhy.AddOrSetValue(pName, pWhy);
end;

procedure TDLT2cConceptSearchTest.Expect(const pName: string);
begin
  var Why: string;
  var Ok: Boolean;
  Assert.IsTrue(FWhy.TryGetValue(pName, Why) and FOk.TryGetValue(pName, Ok), 'outcome recorded: ' + pName);
  Assert.IsTrue(Ok, pName + ' -- ' + Why);
end;

procedure TDLT2cConceptSearchTest.SetupFixture;  // dl:ok cyclomatic-complexity@dce8 -- REVIEWED 2026-12-03 DTEST2c, re-reviewed 2026-12-24 PS26-10B (the table drop is now one call, same scenario): one ordered stateful scenario (edit, reindex, drop tables, backfill) recording a named outcome per Check; splitting it would scatter the state it threads
var
  Roots: TObjectList<TJSONObject>;

  function Concept(const pWords: string; const pMore: array of string): TConceptRes;
  begin
    var Args: TArray<string>:= ['query', '--concept', pWords, '--db', FDb, '--json'];
    for var A: string in pMore do
      Args:= Args + [A];
    var R: TDLRunResult:= TDLEngine.Run(Args, FWork);
    Result.ExitCode:= R.ExitCode;
    Result.Err:= R.StdErr;
    Result.Root:= nil;
    var B: Integer:= R.StdOut.IndexOf('{');
    if B >= 0 then
    begin
      Result.Root:= TJSONObject.ParseJSONValue(R.StdOut.Substring(B)) as TJSONObject;
      if Result.Root <> nil then
        Roots.Add(Result.Root);
    end;
  end;

  function Index: TDLRunResult;
  begin
    Result:= TDLEngine.Run(['index', '--project', TPath.Combine(FFx, 'ConceptFx.dproj'), '--db', FDb], FWork);
  end;

  procedure WriteSrc(const pPath, pText: string);
  begin
    TDLWorkDir.WriteAsciiCrlf(pPath, pText);
  end;

begin
  FOk:= TDictionary<string, Boolean>.Create;
  FWhy:= TDictionary<string, string>.Create;
  Roots:= TObjectList<TJSONObject>.Create(True);
  try
    FWork:= TDLWorkDir.New('conceptsearch');
    FFx:= TPath.Combine(FWork, 'fx');
    FDb:= TPath.Combine(FWork, 'concept.sqlite');
    TDirectory.Copy(TDLPaths.Repo('tests\fixtures\concept-search'), FFx);
    var Extra: string:= TPath.Combine(FFx, 'ExtraUnit.pas');
    var Delta: string:= TPath.Combine(FFx, 'DeltaUnit.pas');

    var Self0: TDLRunResult:= TDLEngine.Run(['selftest', 'ident-words'], FWork);
    Rec('selftest', (Self0.ExitCode = 0) and Self0.StdOut.Contains('IDENTWORDS-OK'), Format('exit=%d out=%s', [Self0.ExitCode, Self0.StdOut.Trim]));

    var Ix: TDLRunResult:= Index;
    Rec('index', Ix.ExitCode = 0, Format('exit=%d err=%s', [Ix.ExitCode, (Ix.StdErr + #10).Split([#10])[0]]));

    var R: TConceptRes:= Concept('apply row changes', []);
    Rec('rank1', (R.ExitCode = 0) and R.Qn(0).EndsWith('TDeltaPipe.ApplyRowDelta'), R.Brief);
    var Positive: Boolean:= (R.ExitCode = 0) and (R.Hits <> nil) and (R.Hits.Count > 0);

    R:= Concept('delta pipe', []);
    Rec('top3', R.HasQ('TDeltaPipe', 3), R.Brief);

    R:= Concept('lantern', []);
    Rec('lantern', R.HasQ('TDeltaPipe.ApplyRowDelta'), R.Brief);
    var Matched: string:= '';
    if (R.Hits <> nil) and (R.Hits.Count > 0) then
      Matched:= (R.Hits.Items[0] as TJSONObject).GetValue('matched').ToString;
    Rec('lanternmatched', Matched.Contains('"remarks"'), 'matched=' + Matched);

    R:= Concept('ApplyRowDelta', []);
    Rec('exactident', R.Qn(0).EndsWith('TDeltaPipe.ApplyRowDelta'), R.Brief);

    R:= Concept('delta pipe', []);
    var NonClass: Integer:= 0;
    var Kinds: string:= '';
    if R.Hits <> nil then
      for var H: TJSONValue in R.Hits do
      begin
        var K: string:= (H as TJSONObject).GetValue<string>('kind');
        Kinds:= Kinds + K + ',';
        if K <> 'class' then
          Inc(NonClass);
      end;
    Rec('unfiltered', NonClass > 0, 'kinds=' + Kinds);
    R:= Concept('delta pipe', ['--kind', 'class']);
    var Total: Integer:= 0;
    NonClass:= 0;
    Kinds:= '';
    if R.Hits <> nil then
      for var H: TJSONValue in R.Hits do
      begin
        Inc(Total);
        var K: string:= (H as TJSONObject).GetValue<string>('kind');
        Kinds:= Kinds + K + ',';
        if K <> 'class' then
          Inc(NonClass);
      end;
    Rec('kindclass', (Total > 0) and (NonClass = 0), 'kinds=' + Kinds + ' ' + R.Brief);

    R:= Concept('apply row changes', []);
    var Shape: Boolean:= (R.Root <> nil) and (R.Hits <> nil) and (R.Hits.Count > 0);
    if Shape then
      Shape:= (R.Root.GetValue<string>('query') = 'apply row changes')
        and (R.Root.GetValue<Integer>('count') = R.Hits.Count) and (R.Root.GetValue('allTermsCount') <> nil);
    if Shape then
    begin
      var X: TJSONObject:= R.Hits.Items[0] as TJSONObject;
      for var N: string in ['rank', 'qname', 'kind', 'file', 'line', 'score', 'matched', 'allTerms'] do
        if X.GetValue(N) = nil then
          Shape:= False;
      if Shape and (X.GetValue<Integer>('rank') <> 1) then
        Shape:= False;
    end;
    Rec('jsonshape', Shape, R.Brief);

    var T: TDLRunResult:= TDLEngine.Run(['query', '--concept', 'apply row changes', '--db', FDb], FWork);
    Rec('textheader', (T.ExitCode = 0)
      and TRegEx.IsMatch(T.StdOut, '(?m)^concept "apply row changes": \d+ hit\(s\) \(\d+ match every word\)')
      and T.StdOut.Contains('TDeltaPipe.ApplyRowDelta'), Format('exit=%d out=%s', [T.ExitCode, (T.StdOut + #10).Split([#10])[0]]));

    R:= Concept('zebra quantum', []);
    Rec('nohitcontrol', Positive, '');
    Rec('nohit', (R.ExitCode = 1) and ((R.Hits = nil) or (R.Hits.Count = 0)), R.Brief);

    var ExtraBase: string:= TFile.ReadAllText(Extra);
    var ExtraWith: string:=
      'unit ExtraUnit;'#10#10'interface'#10#10'type'#10'  TExtra = class'#10'  public'#10'    procedure Placeholder;'#10
      + '    /// <summary>Polishes the quokka whiskers before the parade.</summary>'#10'    procedure PolishWhiskers;'#10'  end;'#10#10
      + 'implementation'#10#10'procedure TExtra.Placeholder;'#10'begin'#10'end;'#10#10'procedure TExtra.PolishWhiskers;'#10'begin'#10'end;'#10#10'end.'#10;
    R:= Concept('quokka whiskers', []);
    Rec('beforeadd', (R.ExitCode = 1) and not R.HasQ('PolishWhiskers'), R.Brief);
    WriteSrc(Extra, ExtraWith);
    Index;
    R:= Concept('quokka whiskers', []);
    Rec('addbydoc', R.HasQ('TExtra.PolishWhiskers'), R.Brief);
    var R2: TConceptRes:= Concept('PolishWhiskers', []);
    Rec('addbyident', R2.HasQ('TExtra.PolishWhiskers'), R2.Brief);
    TFile.WriteAllText(Extra, ExtraBase);
    Index;
    R:= Concept('quokka whiskers', []);
    R2:= Concept('PolishWhiskers', []);
    Rec('removeghost', (R.ExitCode <= 1) and (R2.ExitCode <= 1) and not R.HasQ('PolishWhiskers') and not R2.HasQ('PolishWhiskers'),
      'doc: ' + R.Brief + ' ident: ' + R2.Brief);

    R:= Concept('lantern', []);
    Rec('lanternbefore', R.HasQ('TDeltaPipe.ApplyRowDelta'), R.Brief);
    WriteSrc(Delta, TFile.ReadAllText(Delta).Replace('lantern buffer', 'pelican buffer'));
    Index;
    var ROld: TConceptRes:= Concept('lantern', []);
    var RNew: TConceptRes:= Concept('pelican', []);
    Rec('lanterngone', (ROld.ExitCode <= 1) and not ROld.HasQ('TDeltaPipe.ApplyRowDelta'), ROld.Brief);
    Rec('pelican', RNew.HasQ('TDeltaPipe.ApplyRowDelta'), RNew.Brief);

    var Before: TConceptRes:= Concept('apply row changes', []);
    var BeforeTop: string:= Before.Qn(0);
    Rec('beforedrop', (Before.ExitCode = 0) and BeforeTop.EndsWith('TDeltaPipe.ApplyRowDelta'), Before.Brief);

    var DropDetail: string;
    var Dropped: Boolean:= DropConceptTables(FDb, DropDetail);
    Rec('drop', Dropped, DropDetail);

    var Q: TDLRunResult:= TDLEngine.Run(['query', '--concept', 'apply row changes', '--db', FDb], FWork);
    Rec('exit3', (Q.ExitCode = EXIT_NO_CONCEPT_TABLES)
      and Q.StdErr.Contains('note: this index has no concept-search table yet; run "drag-lint index" on it once')
      and not TRegEx.IsMatch(Q.StdErr, '(?i)exception|access violation|EAbort|stack trace'),
      Format('exit=%d err=%s', [Q.ExitCode, (Q.StdErr + #10).Split([#10])[0]]));

    var Ix2: TDLRunResult:= Index;
    Rec('backfillexit', Ix2.ExitCode = 0, Format('exit=%d err=%s', [Ix2.ExitCode, (Ix2.StdErr + #10).Split([#10])[0]]));
    var After: TConceptRes:= Concept('apply row changes', []);
    Rec('backfillsame', (After.ExitCode = 0) and (After.Qn(0) = BeforeTop) and (BeforeTop <> ''), 'before=' + BeforeTop + ' after=' + After.Qn(0));
    var M: TMatch:= TRegEx.Match(Ix2.Both, '(?m)^Done\. Files: (\d+),.*?skipped (\d+) up-to-date');
    Rec('backfillreparse', M.Success and (StrToInt(M.Groups[1].Value) > 0) and (M.Groups[1].Value = M.Groups[2].Value),
      'summary=' + (Ix2.Both + #10).Split([#10])[0]);
  finally
    Roots.Free;
  end;
end;

procedure TDLT2cConceptSearchTest.TearDownFixture;
begin
  FOk.Free;
  FWhy.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2cConceptSearchTest.SelftestIdentWords;
begin
  Expect('selftest');
end;

procedure TDLT2cConceptSearchTest.FixtureIndexed;
begin
  Expect('index');
end;

procedure TDLT2cConceptSearchTest.ApplyRowChangesRankOne;
begin
  Expect('rank1');
end;

procedure TDLT2cConceptSearchTest.DeltaPipeTopThree;
begin
  Expect('top3');
end;

procedure TDLT2cConceptSearchTest.LanternHitsRemarksOnlyWord;
begin
  Expect('lantern');
end;

procedure TDLT2cConceptSearchTest.LanternMatchedNamesRemarks;
begin
  Expect('lanternmatched');
end;

procedure TDLT2cConceptSearchTest.ExactIdentifierRankOne;
begin
  Expect('exactident');
end;

procedure TDLT2cConceptSearchTest.ControlUnfilteredHasNonClassKind;
begin
  Expect('unfiltered');
end;

procedure TDLT2cConceptSearchTest.KindClassFilters;
begin
  Expect('kindclass');
end;

procedure TDLT2cConceptSearchTest.JsonShape;
begin
  Expect('jsonshape');
end;

procedure TDLT2cConceptSearchTest.TextOutputHeader;
begin
  Expect('textheader');
end;

procedure TDLT2cConceptSearchTest.ControlNoHitHasPositive;
begin
  Expect('nohitcontrol');
end;

procedure TDLT2cConceptSearchTest.NoHitIsExitOne;
begin
  Expect('nohit');
end;

procedure TDLT2cConceptSearchTest.ControlBeforeAddNoHit;
begin
  Expect('beforeadd');
end;

procedure TDLT2cConceptSearchTest.IncrementalAddByDocWords;
begin
  Expect('addbydoc');
end;

procedure TDLT2cConceptSearchTest.IncrementalAddByIdentifier;
begin
  Expect('addbyident');
end;

procedure TDLT2cConceptSearchTest.IncrementalRemoveLeavesNoGhost;
begin
  Expect('removeghost');
end;

procedure TDLT2cConceptSearchTest.ControlLanternBeforeDocEdit;
begin
  Expect('lanternbefore');
end;

procedure TDLT2cConceptSearchTest.DocEditOldWordGone;
begin
  Expect('lanterngone');
end;

procedure TDLT2cConceptSearchTest.DocEditNewWordFound;
begin
  Expect('pelican');
end;

procedure TDLT2cConceptSearchTest.ControlWorksBeforeDrop;
begin
  Expect('beforedrop');
end;

procedure TDLT2cConceptSearchTest.DropTablesHelper;
begin
  Expect('drop');
end;

procedure TDLT2cConceptSearchTest.DroppedTablesExitThree;
begin
  Expect('exit3');
end;

procedure TDLT2cConceptSearchTest.BackfillIndexExitsZero;
begin
  Expect('backfillexit');
end;

procedure TDLT2cConceptSearchTest.BackfillSameAnswer;
begin
  Expect('backfillsame');
end;

procedure TDLT2cConceptSearchTest.BackfillReparsedNothing;
begin
  Expect('backfillreparse');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2cConceptSearchTest);

end.
