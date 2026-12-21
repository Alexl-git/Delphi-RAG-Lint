unit DLT.T5as1.DocExceptionTransitiveWriter;

/// <summary>The transitive exception cref WRITER: via-attribution, bounds, agreement with doc-drift, idempotence, reaping, rename, human tags untouchable (run_doc_exception_transitive_writer.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_exception_transitive_writer.ps1 (19 tests, one per Check). Category t5as1.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as1.Common;

type
  /// <summary>Transitive exception cref writer on the transitive_writer fixture (run_doc_exception_transitive_writer.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as1')]
  TDLT5as1DocExceptionTransitiveWriterTest = class
  strict private
    FWork: string;
    FWorkHuman: string;
    FRec: TT5Rec;
  public
    /// <summary>Runs the five phases once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folders.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('fixture indexed', 'c00')]
    [TestCase('1 NoDocDelegates gets an EBoom tag attributed to its callee', 'c01')]
    [TestCase('2a HelperRaise still carries its OWN message, unattributed', 'c02')]
    [TestCase('2b NoDocOwnAndVia puts its OWN message first, then the via', 'c03')]
    [TestCase('3 NoDocTwoHops gets NO tag (one hop is the bound, both sides)', 'c04')]
    [TestCase('4 NoDocRtlOnly gets NO tag (unresolved callee is not evidence)', 'c05')]
    [TestCase('5 NoDocRecursive is exactly its own message, with no self-attribution', 'c06')]
    [TestCase('6 NoDocMulti gets EBoom then EOther, each via its own callee', 'c07')]
    [TestCase('7 NoDocTwoVia lists its callees in name order, not edge-row order', 'c08')]
    [TestCase('8 NoDocFanOut names three callees then counts the rest', 'c09')]
    [TestCase('9a the tag assertion 1 wanted is actually IN the file', 'c10')]
    [TestCase('9b doc-drift does not report the tag the writer just wrote', 'c11')]
    [TestCase('12 a second --apply leaves the file byte-identical', 'c12')]
    [TestCase('10a the via tag is GONE once the callee stops raising', 'c13')]
    [TestCase('10b NoDocOwnAndVia keeps its OWN message through the reap', 'c14')]
    [TestCase('11 a dry run after renaming the callee re-attributes the via', 'c15')]
    [TestCase('13a ViaHelper keeps the human sentence verbatim', 'c16')]
    [TestCase('13b and did NOT stamp it as engine-owned', 'c17')]
    [TestCase('13c StillWrong is STILL reported (the rule was not weakened)', 'c18')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

type
  /// <summary>One exception tag: class name and body without engine markers.</summary>
  TExcBody = record
    Cls: string;
    Body: string;
  end;

/// <summary>The exception tags of a doc render or block, flattened like the runner's ExcBodies.</summary>
function ExcBodies(const pDoc: string): TArray<TExcBody>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(TT5.FlatDoc(pDoc), '<exception cref="([^"]+)">(.*?)</exception>') do
  begin
    var E: TExcBody;
    E.Cls:= M.Groups[1].Value;
    E.Body:= TRegEx.Replace(M.Groups[2].Value, '<!--.*?-->', '').Trim;
    Result:= Result + [E];
  end;
end;

/// <summary>The exception tags of the doc block directly above the first occurrence of pDeclName + ';'.</summary>
function ExcBodiesInFile(const pText, pDeclName: string): TArray<TExcBody>;
begin
  Result:= nil;
  var I: Integer:= pText.IndexOf(pDeclName + ';');
  if I < 0 then Exit;
  var Lines: TArray<string>:= TD1.Lines(pText.Substring(0, I));
  var Last: Integer:= High(Lines);
  while (Last >= 0) and (Lines[Last].Trim = '') do Dec(Last);
  var Blk: string:= '';
  var K: Integer:= Last;
  while (K >= 0) and Lines[K].TrimLeft.StartsWith('///') do
  begin
    Blk:= Lines[K] + (if Blk = '' then '' else #13#10 + Blk);
    Dec(K);
  end;
  Result:= ExcBodies(Blk);
end;

/// <summary>Whether the tags are exactly one (class, body) pair.</summary>
function Only(const pRows: TArray<TExcBody>; const pCls, pBody: string): Boolean;
begin
  Result:= (Length(pRows) = 1) and (pRows[0].Cls = pCls) and (pRows[0].Body = pBody);
end;

/// <summary>The tags as 'Cls=Body | ...' for a failure message.</summary>
function Show(const pRows: TArray<TExcBody>): string;
begin
  Result:= 'got:';
  for var R: TExcBody in pRows do
    Result:= Result + ' ' + R.Cls + '=''' + R.Body + ''' |';
end;

procedure TDLT5as1DocExceptionTransitiveWriterTest.SetupFixture;
begin
  FRec:= TT5Rec.Create;
  var Src, SrcHuman: string;
  FWork:= TFX.Stage('t5trw', ['tests\autodoc\fixtures\docdrift\transitive_writer.pas'], Src);
  var Target: string:= Src + '\transitive_writer.pas';
  var Db: string:= FWork + '\w.sqlite';
  var Fixture: string:= TFX.Fixture('tests\autodoc\fixtures\docdrift\transitive_writer.pas');
  TD1.Idx(Src, Db, FWork);
  FRec.Note('c00', TFile.Exists(Db), Db);
  { PHASE 1: rendering }
  var Delegates: TArray<TExcBody>:= ExcBodies(TT5.DocFor('transitive_writer.NoDocDelegates', Db, FWork));
  var Helper: TArray<TExcBody>:= ExcBodies(TT5.DocFor('transitive_writer.HelperRaise', Db, FWork));
  var OwnAndVia: TArray<TExcBody>:= ExcBodies(TT5.DocFor('transitive_writer.NoDocOwnAndVia', Db, FWork));
  var TwoHops: TArray<TExcBody>:= ExcBodies(TT5.DocFor('transitive_writer.NoDocTwoHops', Db, FWork));
  var RtlOnly: TArray<TExcBody>:= ExcBodies(TT5.DocFor('transitive_writer.NoDocRtlOnly', Db, FWork));
  var Recursive: TArray<TExcBody>:= ExcBodies(TT5.DocFor('transitive_writer.NoDocRecursive', Db, FWork));
  var Multi: TArray<TExcBody>:= ExcBodies(TT5.DocFor('transitive_writer.NoDocMulti', Db, FWork));
  var TwoVia: TArray<TExcBody>:= ExcBodies(TT5.DocFor('transitive_writer.NoDocTwoVia', Db, FWork));
  var FanOut: TArray<TExcBody>:= ExcBodies(TT5.DocFor('transitive_writer.NoDocFanOut', Db, FWork));
  FRec.Note('c01', Only(Delegates, 'EBoom', 'via transitive_writer.HelperRaise: boom'), Show(Delegates));
  FRec.Note('c02', Only(Helper, 'EBoom', 'boom'), Show(Helper));
  FRec.Note('c03', Only(OwnAndVia, 'EBoom', 'mine; via transitive_writer.HelperRaise: boom'), Show(OwnAndVia));
  FRec.Note('c04', Length(TwoHops) = 0, Show(TwoHops));
  FRec.Note('c05', Length(RtlOnly) = 0, Show(RtlOnly));
  FRec.Note('c06', (Length(Recursive) = 1) and (Recursive[0].Body = 'rec'), Show(Recursive));
  FRec.Note('c07', (Length(Multi) = 2) and (Multi[0].Cls = 'EBoom') and (Multi[0].Body = 'via transitive_writer.HelperRaise: boom') and
    (Multi[1].Cls = 'EOther') and (Multi[1].Body = 'via transitive_writer.OtherRaise: other'), Show(Multi));
  FRec.Note('c08', (Length(TwoVia) = 1) and (TwoVia[0].Body = 'via transitive_writer.AaRaise: aa; via transitive_writer.ZzRaise: zz'), Show(TwoVia));
  FRec.Note('c09', (Length(FanOut) = 1) and
    (FanOut[0].Body = 'via transitive_writer.FanA: a; via transitive_writer.FanB: b; via transitive_writer.FanC: c (+1 more)'), Show(FanOut));
  { PHASE 2: agreement with doc-drift, idempotence }
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply', '--no-backup'], FWork);
  TD1.Idx(Src, Db, FWork);
  var Applied: string:= TD1.Get(Target);
  var Drift: string:= TT5.StdOut(['doc-drift', '--qname', 'transitive_writer.NoDocDelegates', '--db', Db, '--json'], FWork);
  FRec.Note('c10', TD1.M(Applied, 'via transitive_writer\.HelperRaise: boom'), 'without this, c11 is silent-because-empty');
  FRec.Note('c11', not TD1.M(Drift, 'ddExceptionNotRaised'), Drift);
  var H1: string:= TD1.Md5(Target);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply', '--no-backup'], FWork);
  var H2: string:= TD1.Md5(Target);
  FRec.Note('c12', H1 = H2, H1 + ' -> ' + H2);
  { PHASE 3: reaping }
  var Txt: string:= TD1.Get(Target).Replace('raise EBoom.Create(''boom'');', 'WriteLn(''boom'');');
  TFile.WriteAllText(Target, Txt, TEncoding.ASCII);
  TD1.Idx(Src, Db, FWork);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply', '--no-backup'], FWork);
  TD1.Idx(Src, Db, FWork);
  var Reaped: string:= TD1.Get(Target);
  FRec.Note('c13', not TD1.M(Reaped, 'via transitive_writer\.HelperRaise'), 'an engine-owned attribution survived its evidence');
  var OwnAfter: TArray<TExcBody>:= ExcBodiesInFile(Reaped, 'procedure NoDocOwnAndVia');
  FRec.Note('c14', (Length(OwnAfter) = 1) and (OwnAfter[0].Body = 'mine'), Show(OwnAfter));
  { PHASE 4: rename the callee }
  TFile.Copy(Fixture, Target, True);
  TD1.Idx(Src, Db, FWork);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply', '--no-backup'], FWork);
  var Renamed: string:= '';
  for var L: string in TFile.ReadAllLines(Target) do
    Renamed:= Renamed + (if L.TrimLeft.StartsWith('///') then L else TRegEx.Replace(L, '\bHelperRaise\b', 'HelperRaise2')) + #13#10;
  TFile.WriteAllText(Target, Renamed, TEncoding.ASCII);
  TD1.Idx(Src, Db, FWork);
  var Dry: string:= TT5.StdOut(['document', '--unit', Target, '--db', Db], FWork);
  FRec.Note('c15', TD1.M(TT5.FlatDoc(Dry), 'via transitive_writer\.HelperRaise2'), 'a stale callee name must be rewritten');
  { PHASE 5: a human tag stays untouchable }
  FWorkHuman:= TFX.Stage('t5trwh', ['tests\autodoc\fixtures\docdrift\transitive.pas'], SrcHuman);
  var HTarget: string:= SrcHuman + '\transitive.pas';
  var HDb: string:= FWorkHuman + '\h.sqlite';
  TD1.Idx(SrcHuman, HDb, FWorkHuman);
  TD1.Spawn(['document', '--unit', HTarget, '--db', HDb, '--apply', '--no-backup'], FWorkHuman);
  var HAfter: string:= TD1.Get(HTarget);
  FRec.Note('c16', TD1.M(HAfter, '<exception cref="EBoom">Raised by the helper\.</exception>'));
  FRec.Note('c17', not TD1.M(HAfter, 'Raised by the helper\.[\s\S]{0,40}drag-lint:auto exc'));
  TD1.Idx(SrcHuman, HDb, FWorkHuman);
  var HDrift: string:= TT5.StdOut(['doc-drift', '--qname', 'transitive.StillWrong', '--db', HDb, '--json'], FWorkHuman);
  FRec.Note('c18', TD1.M(HDrift, 'ddExceptionNotRaised'), HDrift);
end;

procedure TDLT5as1DocExceptionTransitiveWriterTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWorkHuman);
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as1DocExceptionTransitiveWriterTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as1DocExceptionTransitiveWriterTest);

end.
