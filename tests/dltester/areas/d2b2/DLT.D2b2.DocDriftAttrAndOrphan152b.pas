unit DLT.D2b2.DocDriftAttrAndOrphan152b;

/// <summary>doc-drift ignores attribute arguments; document --apply keeps multi-name / var param tags and marks only true orphans (run_doc_drift_attr_and_orphan_152b.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_drift_attr_and_orphan_152b.ps1 (13 checks -> 13 tests). Category d2b2.
/// A / A+ run for both lint-all and `lint file --project-rules`; B / C / D are the document --apply tag-byte checks.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Attribute-argument drift and orphan param tags.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DocDriftAttrAndOrphan152bTest = class
  strict private
    FWork: string;
    FAllRows: Integer;
    FOneRows: Integer;
    FAllAttr: Integer;
    FOneAttr: Integer;
    FAllControl: Integer;
    FOneControl: Integer;
    FBeforeCount: Integer;
    FKeepOk: Boolean;
    FNotStale: Boolean;
    FNoDup: Boolean;
    FOrphanMarked: Boolean;
    FOrphanBytes: Boolean;
    FIdempotent: Boolean;
  public
    /// <summary>Runs the whole scenario once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>SANITY lint-all: JSON parsed to rows.</summary>
    [Test] procedure SanityLintAllRows;
    /// <summary>A lint-all: attribute argument is not a param.</summary>
    [Test] procedure ALintAllNoDriftOnAttribute;
    /// <summary>A+ lint-all: positive control Real(AValue) still reports.</summary>
    [Test] procedure APlusLintAllControl;
    /// <summary>SANITY lint: JSON parsed to rows.</summary>
    [Test] procedure SanityLintRows;
    /// <summary>A lint: attribute argument is not a param.</summary>
    [Test] procedure ALintNoDriftOnAttribute;
    /// <summary>A+ lint: positive control Real(AValue) still reports.</summary>
    [Test] procedure APlusLintControl;
    /// <summary>SANITY: fixture has the 3 tags.</summary>
    [Test] procedure SanityThreeTags;
    /// <summary>B: multi-name and var-prefixed tags keep their bytes.</summary>
    [Test] procedure BTagsKeepBytes;
    /// <summary>B: they are not marked stale.</summary>
    [Test] procedure BNotMarkedStale;
    /// <summary>B: no duplicate auto tag for S / WordDelims / Pos.</summary>
    [Test] procedure BNoDuplicateAutoTag;
    /// <summary>C: CONTROL true orphan AViewInfo is marked.</summary>
    [Test] procedure COrphanMarked;
    /// <summary>C: and keeps its bytes before the marker.</summary>
    [Test] procedure COrphanKeepsBytes;
    /// <summary>D: second --apply is idempotent.</summary>
    [Test] procedure DSecondApplyIdempotent;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Json,
  DLT.WorkDir,
  DLT.Doc1.Util,
  DLT.Doc2.Util;

const
  ATTR_LINE = 8;
  REAL_LINE = 12;
  FIXTURE = 'unit doc152b;'#10#10'interface'#10#10'type'#10'  TFx = class'#10'  public'#10 +
    '    /// <summary>Attribute argument is not a parameter.</summary>'#10 +
    '    [Test] [Ignore(''awaits Task 4 reader (doc section 8)'')]'#10'    procedure StoredLayout;'#10#10 +
    '    /// <summary>Real param, no tag: control.</summary>'#10'    [Test] [Ignore(''x'')]'#10 +
    '    procedure Real(AValue: Integer);'#10'  end;'#10#10'/// <summary>Position of a word.</summary>'#10 +
    '/// <param name="N"> (cardinal) </param>'#10'/// <param name="S, WordDelims"> (string) </param>'#10 +
    '/// <param name="var Pos"> (cardinal) </param>'#10 +
    'function WordPosition(const N: cardinal; const S, WordDelims: string; var Pos: cardinal): Boolean;'#10#10 +
    '/// <summary>Cell value.</summary>'#10'/// <param name="AView"> (view) </param>'#10 +
    '/// <param name="AViewInfo"> (gone) </param>'#10'function CellValueToDouble(AView: Integer): Double;'#10#10 +
    'implementation'#10#10'procedure TFx.StoredLayout;'#10'begin'#10'end;'#10#10'procedure TFx.Real(AValue: Integer);'#10 +
    'begin'#10'end;'#10#10 +
    'function WordPosition(const N: cardinal; const S, WordDelims: string; var Pos: cardinal): Boolean;'#10'begin'#10 +
    '  Result:= True;'#10'end;'#10#10'function CellValueToDouble(AView: Integer): Double;'#10'begin'#10'  Result:= 0;'#10 +
    'end;'#10#10'end.'#10;

function DriftAt(const pF: TDLFindings; pLine: Integer): TArray<TDLFinding>;
begin
  Result:= nil;
  for var X: TDLFinding in pF.Items do
    if (X.Rule = 'doc-drift') and (X.StartLine = pLine) then
      Result:= Result + [X];
end;

function ControlHits(const pF: TDLFindings): Integer;
begin
  Result:= 0;
  for var X: TDLFinding in DriftAt(pF, REAL_LINE) do
    if TRegEx.IsMatch(X.Message, 'AValue', [roIgnoreCase]) then
      Inc(Result);
end;

function TagLines(const pPath: string; const pNames: TArray<string>): TArray<string>;
begin
  Result:= nil;
  for var L: string in TD1.Lines(TD1.Get(pPath)) do
    for var N: string in pNames do
      if L.Contains('<param name="' + N + '"') then
      begin
        Result:= Result + [L];
        Break;
      end;
end;

function InList(const pList: TArray<string>; const pText: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if S = pText then
      Exit(True);
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.SetupFixture;
begin
  var Dir: string;
  FWork:= TD1.NewWork('d2b2drift152b', Dir);
  Dir:= FWork;
  var Src: string:= Dir + '\doc152b.pas';
  var Db: string:= Dir + '\doc152b.sqlite';
  TD1.Put(Src, FIXTURE);
  TD1.Spawn(['index', Dir, '--db', Db, '--library-db', 'none'], Dir);
  var La: TDLFindings:= TD2.FindingsOf(TD1.Spawn(['lint-all', '--db', Db, '--json', '--library-db', 'none'], Dir).StdOut);
  var Lo: TDLFindings:= TD2.FindingsOf(TD1.Spawn(['lint', Src, '--db', Db, '--project-rules', '--format', 'json', '--library-db', 'none'], Dir).StdOut);
  FAllRows:= Length(La.Items);
  FOneRows:= Length(Lo.Items);
  FAllAttr:= Length(DriftAt(La, ATTR_LINE));
  FOneAttr:= Length(DriftAt(Lo, ATTR_LINE));
  FAllControl:= ControlHits(La);
  FOneControl:= ControlHits(Lo);
  var Names: TArray<string>:= ['S, WordDelims', 'var Pos', 'AViewInfo'];
  var Before: TArray<string>:= TagLines(Src, Names);
  FBeforeCount:= Length(Before);
  TD1.Spawn(['document', '--unit', Src, '--apply', '--db', Db, '--library-db', 'none'], Dir);
  var After: TArray<string>:= TagLines(Src, Names);
  var Text: string:= TD1.Get(Src);
  var Keep: TArray<string>:= nil;
  for var A: string in After do
    if A.Contains('S, WordDelims') or A.Contains('var Pos') then
      Keep:= Keep + [A];
  FKeepOk:= (FBeforeCount = 3) and InList(Keep, Before[0]) and InList(Keep, Before[1]);  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: the fixture's three tags
  FNotStale:= True;
  for var K: string in Keep do
    if TD1.M(K, 'no longer exists') then
      FNotStale:= False;
  FNoDup:= TRegEx.Matches(Text, '<param name="(S|WordDelims|Pos)"').Count = 0;
  var Orph: TArray<string>:= nil;
  for var A: string in After do
    if A.Contains('AViewInfo') then
      Orph:= Orph + [A];
  FOrphanMarked:= (Length(Orph) = 1) and TD1.M(Orph[0], 'param no longer exists');
  FOrphanBytes:= (FBeforeCount = 3) and (Length(Orph) = 1) and Orph[0].StartsWith(Before[2]);  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: the fixture's third tag (AViewInfo)
  TD1.Spawn(['index', Dir, '--db', Db, '--library-db', 'none'], Dir);
  var H1: string:= TD1.Md5(Src);
  TD1.Spawn(['document', '--unit', Src, '--apply', '--db', Db, '--library-db', 'none'], Dir);
  FIdempotent:= H1 = TD1.Md5(Src);
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.SanityLintAllRows;
begin
  Assert.IsTrue(FAllRows >= 1, 'lint-all JSON parsed to no rows');
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.ALintAllNoDriftOnAttribute;
begin
  Assert.AreEqual(0, FAllAttr, 'doc-drift rows on StoredLayout');
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.APlusLintAllControl;
begin
  Assert.IsTrue(FAllControl >= 1, 'Real(AValue) must still report the missing <param>');
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.SanityLintRows;
begin
  Assert.IsTrue(FOneRows >= 1, 'lint JSON parsed to no rows');
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.ALintNoDriftOnAttribute;
begin
  Assert.AreEqual(0, FOneAttr, 'doc-drift rows on StoredLayout');
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.APlusLintControl;
begin
  Assert.IsTrue(FOneControl >= 1, 'Real(AValue) must still report the missing <param>');
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.SanityThreeTags;
begin
  Assert.AreEqual(3, FBeforeCount, 'tags in the fixture');  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST2b: the fixture's three tags
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.BTagsKeepBytes;
begin
  Assert.IsTrue(FKeepOk, 'multi-name / var-prefixed tags changed');
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.BNotMarkedStale;
begin
  Assert.IsTrue(FNotStale, 'a kept tag was marked "no longer exists"');
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.BNoDuplicateAutoTag;
begin
  Assert.IsTrue(FNoDup, 'duplicate auto tag for S / WordDelims / Pos');
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.COrphanMarked;
begin
  Assert.IsTrue(FOrphanMarked, 'AViewInfo not marked "param no longer exists"');
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.COrphanKeepsBytes;
begin
  Assert.IsTrue(FOrphanBytes, 'AViewInfo tag lost its bytes before the marker');
end;

procedure TDLD2b2DocDriftAttrAndOrphan152bTest.DSecondApplyIdempotent;
begin
  Assert.IsTrue(FIdempotent, 'second apply changed the file');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DocDriftAttrAndOrphan152bTest);

end.
