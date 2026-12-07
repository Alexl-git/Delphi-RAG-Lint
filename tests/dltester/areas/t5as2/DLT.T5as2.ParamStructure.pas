unit DLT.T5as2.ParamStructure;

/// <summary>Auto-Document phase 3 (A3/A4, rulings D-3 and D-4): every parameter gets a structural tag, meaning is harvested only from a comment in the parameter list, hand-written meaning survives, and doc-drift accepts what document wrote.</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_param_structure.ps1 (19 checks -> 19 tests). Category t5as2. The lint-all arm runs as a spawned engine.</remarks>

interface

uses
  DUnitX.TestFramework;  // dl:ok used-unit-not-resolvable@104a -- REVIEWED 2026-12-07 DTEST5A: DUnitX is not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit

type
  /// <summary>run_doc_p3_param_structure.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as2')]
  TDLT5as2ParamStructureTest = class
  strict private
    FWork: string;
    FTarget: string;  // dl:ok field-could-be-local@74d5 -- REVIEWED 2026-12-07 DTEST5A: fixture field kept beside the twin set-up as in the runner script scope
    FPre: TArray<string>;
    FBlkPlain: string;
    FBlkNoted: string;
    FBlkGrouped: string;
    FBlkKept: string;
    FBlkKept2: string;
    FMd5One: string;
    FMd5Two: string;
    FMissing: string;
    FDrift2: string;
    FAscii: Boolean;
    function Body(const pBlock, pName: string): string;
  public
    /// <summary>Stages the fixture, indexes it and runs the engine steps once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>PRECONDITION: the only /// lines are Kept's hand-written pair.</summary>
    [Test] procedure PreconditionOnlyKeptDoc;
    /// <summary>PRECONDITION: the parameter-list comments the harvest reads are present.</summary>
    [Test] procedure PreconditionParamComments;
    /// <summary>de-vacuator: Plain rendered a doc block.</summary>
    [Test] procedure PlainGotBlock;
    /// <summary>de-vacuator: Noted rendered a doc block.</summary>
    [Test] procedure NotedGotBlock;
    /// <summary>de-vacuator: Grouped rendered a doc block.</summary>
    [Test] procedure GroupedGotBlock;
    /// <summary>de-vacuator: Kept rendered a doc block.</summary>
    [Test] procedure KeptGotBlock;
    /// <summary>D-3 STRUCTURE: Plain's undocumented params both get a param tag.</summary>
    [Test] procedure PlainBothParamsTagged;
    /// <summary>D-3 STRUCTURE: their bodies are their declared types.</summary>
    [Test] procedure PlainBodiesAreTypes;
    /// <summary>D-3 MEANING: AFirst's body is the comment beside it.</summary>
    [Test] procedure NotedFirstMeaning;
    /// <summary>D-3 MEANING: ASecond's body is its own comment.</summary>
    [Test] procedure NotedSecondMeaning;
    /// <summary>D-3 MEANING: a comment beside one name of a group is that name's.</summary>
    [Test] procedure GroupedLeftMeaning;
    /// <summary>D-3 MEANING: the group's post-type comment covers the name without its own.</summary>
    [Test] procedure GroupedRightMeaning;
    /// <summary>D-4: a hand-written param body is preserved on the first apply.</summary>
    [Test] procedure KeptBodyPreservedFirst;
    /// <summary>IDEMPOTENT: a second apply after a reindex is byte-identical.</summary>
    [Test] procedure SecondApplyIdentical;
    /// <summary>D-4: the hand-written body is still untouched after a second apply.</summary>
    [Test] procedure KeptBodyPreservedSecond;
    /// <summary>D-4 de-vacuator: the hand-written summary survived too.</summary>
    [Test] procedure KeptSummarySurvived;
    /// <summary>A4: doc-drift reports no "has no param tag" for a file document just wrote.</summary>
    [Test] procedure DriftCleanAfterDocument;
    /// <summary>A4 de-vacuator: a param with no tag is still reported.</summary>
    [Test] procedure DriftStillFires;
    /// <summary>ENCODING: the applied file is strict 7-bit ASCII.</summary>
    [Test] procedure EncodingAscii;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.FX,
  DLT.Doc2.Util,
  DLT.T5as2.Common,
  DLT.WorkDir;

const
  KEPT_BODY = 'Hand-written meaning that must survive every re-run.';

function MatchingLines(const pText, pPattern: string): string;
begin
  Result:= '';
  for var L: string in pText.Split([#10]) do
    if TRegEx.IsMatch(L, pPattern) then
      Result:= Result + L.Trim + ' | ';
end;

function TDLT5as2ParamStructureTest.Body(const pBlock, pName: string): string;  // dl:ok method-could-be-static@f9cf -- REVIEWED 2026-12-07 DTEST5A: DUnitX fixture method kept as an instance method like its siblings
begin
  T5S2.ParamBody(pBlock, pName, Result);
end;

procedure TDLT5as2ParamStructureTest.SetupFixture;
begin
  var Src: string;
  FWork:= TFX.Stage('t5as2paramstruct', ['tests\autodoc\fixtures\docp3\paramdoc.pas'], Src);
  FTarget:= TPath.Combine(Src, 'paramdoc.pas');
  var Db: string:= TPath.Combine(FWork, 'p.sqlite');
  TFX.Index(Src, Db, FWork);
  FPre:= TFile.ReadAllLines(FTarget);
  TFX.Document(['document', '--unit', FTarget, '--db', Db, '--apply', '--no-backup'], FWork);
  FMd5One:= TD2.Md5(FTarget);
  var Lines: TArray<string>:= TFile.ReadAllLines(FTarget);
  FBlkPlain:= TD2.BlockAbove(Lines, '^function Plain\(');
  FBlkNoted:= TD2.BlockAbove(Lines, '^function Noted\(');
  FBlkGrouped:= TD2.BlockAbove(Lines, '^function Grouped\(');
  FBlkKept:= TD2.BlockAbove(Lines, '^function Kept\(');
  TFX.Index(Src, Db, FWork);
  TFX.Document(['document', '--unit', FTarget, '--db', Db, '--apply', '--no-backup'], FWork);
  FMd5Two:= TD2.Md5(FTarget);
  FBlkKept2:= TD2.BlockAbove(TFile.ReadAllLines(FTarget), '^function Kept\(');
  FMissing:= MatchingLines(T5S2.Spawn(['lint-all', Src, '--db', Db, '--rule', 'doc-drift'], FWork).Both, 'has no <param> tag');
  var Edited: TArray<string>:= TFile.ReadAllLines(FTarget);
  for var I: Integer:= 0 to High(Edited) do
    if Edited[I] = 'function Plain(AFirst: Integer; ASecond: string): Integer;' then
      Edited[I]:= 'function Plain(AFirst: Integer; ASecond: string; AThird: Boolean): Integer;';
  TD2.Put(FTarget, string.Join(#13#10, Edited) + #13#10);
  TFX.Index(Src, Db, FWork);
  FDrift2:= MatchingLines(T5S2.Spawn(['lint-all', Src, '--db', Db, '--rule', 'doc-drift'], FWork).Both, 'AThird.*has no <param> tag|has no <param> tag.*AThird');
  FAscii:= TD2.IsAscii(FTarget);
end;

procedure TDLT5as2ParamStructureTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT5as2ParamStructureTest.PreconditionOnlyKeptDoc;
begin
  var N: Integer:= 0;
  for var L: string in FPre do
    if TRegEx.IsMatch(L, '^\s*///') then
      Inc(N);
  Assert.AreEqual(2, N, 'count of /// lines');
end;

procedure TDLT5as2ParamStructureTest.PreconditionParamComments;
begin
  var A: Integer:= 0;
  var B: Integer:= 0;
  for var L: string in FPre do
  begin
    if L.Contains('{ how many times to repeat }') then
      Inc(A);
    if L.Contains('{ the label shown to the user }') then
      Inc(B);
  end;
  Assert.IsTrue((A = 1) and (B = 1), 'a=' + IntToStr(A) + ' b=' + IntToStr(B));
end;

procedure TDLT5as2ParamStructureTest.PlainGotBlock;
begin
  Assert.IsTrue(FBlkPlain.Contains('///'), TD2.Flat(FBlkPlain));
end;

procedure TDLT5as2ParamStructureTest.NotedGotBlock;
begin
  Assert.IsTrue(FBlkNoted.Contains('///'), TD2.Flat(FBlkNoted));
end;

procedure TDLT5as2ParamStructureTest.GroupedGotBlock;
begin
  Assert.IsTrue(FBlkGrouped.Contains('///'), TD2.Flat(FBlkGrouped));
end;

procedure TDLT5as2ParamStructureTest.KeptGotBlock;
begin
  Assert.IsTrue(FBlkKept.Contains('///'), TD2.Flat(FBlkKept));
end;

procedure TDLT5as2ParamStructureTest.PlainBothParamsTagged;
begin
  var A, B: string;
  Assert.IsTrue(T5S2.ParamBody(FBlkPlain, 'AFirst', A) and T5S2.ParamBody(FBlkPlain, 'ASecond', B), TD2.Flat(FBlkPlain));
end;

procedure TDLT5as2ParamStructureTest.PlainBodiesAreTypes;
begin
  Assert.IsTrue((Body(FBlkPlain, 'AFirst') = 'Integer') and (Body(FBlkPlain, 'ASecond') = 'string'),
    'first=[' + Body(FBlkPlain, 'AFirst') + '] second=[' + Body(FBlkPlain, 'ASecond') + ']');
end;

procedure TDLT5as2ParamStructureTest.NotedFirstMeaning;
begin
  Assert.AreEqual('how many times to repeat', Body(FBlkNoted, 'AFirst'), 'got');
end;

procedure TDLT5as2ParamStructureTest.NotedSecondMeaning;
begin
  Assert.AreEqual('the label shown to the user', Body(FBlkNoted, 'ASecond'), 'got');
end;

procedure TDLT5as2ParamStructureTest.GroupedLeftMeaning;
begin
  Assert.AreEqual('the left edge', Body(FBlkGrouped, 'ALeft'), 'got');
end;

procedure TDLT5as2ParamStructureTest.GroupedRightMeaning;
begin
  Assert.AreEqual('a coordinate, in pixels', Body(FBlkGrouped, 'ARight'), 'got');
end;

procedure TDLT5as2ParamStructureTest.KeptBodyPreservedFirst;
begin
  Assert.AreEqual(KEPT_BODY, Body(FBlkKept, 'AKept'), 'got');
end;

procedure TDLT5as2ParamStructureTest.SecondApplyIdentical;
begin
  Assert.AreEqual(FMd5One, FMd5Two, 'md5 changed');
end;

procedure TDLT5as2ParamStructureTest.KeptBodyPreservedSecond;
begin
  Assert.AreEqual(KEPT_BODY, Body(FBlkKept2, 'AKept'), 'got');
end;

procedure TDLT5as2ParamStructureTest.KeptSummarySurvived;
begin
  Assert.IsTrue(FBlkKept2.Contains('Hand-written, and authoritative.'), TD2.Flat(FBlkKept2));
end;

procedure TDLT5as2ParamStructureTest.DriftCleanAfterDocument;
begin
  Assert.AreEqual('', FMissing, 'doc-drift lines');
end;

procedure TDLT5as2ParamStructureTest.DriftStillFires;
begin
  Assert.AreNotEqual('', FDrift2, 'doc-drift no longer reports AThird');
end;

procedure TDLT5as2ParamStructureTest.EncodingAscii;
begin
  Assert.IsTrue(FAscii, 'non-ASCII byte');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as2ParamStructureTest);

end.
