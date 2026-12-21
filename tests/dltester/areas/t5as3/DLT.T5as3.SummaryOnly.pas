unit DLT.T5as3.SummaryOnly;

/// <summary>A summary-only hand comment is repaired in place -- one block, no duplicate (run_doc_p3_summaryonly.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_summaryonly.ps1 (12 tests, one per Check). Category t5as3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as3.Common;

type
  /// <summary>document --qname --apply on a symbol holding only an empty summary (run_doc_p3_summaryonly.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as3')]
  TDLT5as3SummaryOnlyTest = class
  strict private
    FWork: string;
    FRec: TT53Rec;
  public
    /// <summary>Stages summaryonly.pas and drives the engine once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('index exits 0', 'c01')]
    [TestCase('document --qname --apply exits 0', 'c02')]
    [TestCase('1. action = extended (repair path, NOT a fresh second insert)', 'c03')]
    [TestCase('Echo3 decl found', 'c04')]
    [TestCase('1. no duplicate <summary> tag in Echo3 block', 'c05')]
    [TestCase('1. exactly one <returns> tag in Echo3 block (no duplicate block)', 'c06')]
    [TestCase('2. the empty hand-written <summary> is removed', 'c07')]
    [TestCase('3. managed <returns> present with the mined Observed case', 'c08')]
    [TestCase('3. facts block present with Called from:', 'c09')]
    [TestCase('4. second apply reports edits=0', 'c10')]
    [TestCase('4. second apply reports applied=false', 'c11')]
    [TestCase('4. idempotent: file byte-identical after reindex + 2nd apply', 'c12')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

procedure TDLT5as3SummaryOnlyTest.SetupFixture;
begin
  FRec:= TT53Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5sumonly', ['tests\autodoc\fixtures\docp3\summaryonly.pas'], Src);
  var Target: string:= Src + '\summaryonly.pas';
  var Db: string:= FWork + '\docp3summaryonly.sqlite';
  FRec.Note('c01', TD1.Idx(Src, Db, FWork) = 0);
  var R: TDLProcResult:= TD1.Spawn(['document', '--qname', 'summaryonly.Echo3', '--db', Db, '--apply', '--json'], FWork);
  FRec.Note('c02', R.ExitCode = 0);
  FRec.Note('c03', TD1.M(R.StdOut, '"action":"extended"'), R.StdOut);
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(Target));
  var Block: string:= TD1.BlockAbove(Lines, '^function Echo3\(AValue: Integer\): Integer;');
  var DeclFound: Boolean:= False;
  for var L0: string in Lines do
    if TD1.M(L0, '^function Echo3\(AValue: Integer\): Integer;') then DeclFound:= True;
  FRec.Note('c04', DeclFound);
  FRec.Note('c05', TT53.Count(Block, '<summary>') <= 1, Block);
  FRec.Note('c06', TT53.Count(Block, '<returns>') = 1, Block);
  var Left: Boolean:= False;
  for var L: string in Lines do
    if L.Trim = '/// <summary></summary>' then Left:= True;
  FRec.Note('c07', not Left);
  FRec.Note('c08', TD1.M(Block, TRegEx.Escape('<returns><!-- drag-lint:auto -->') + '(?:[^<]*-- )?Observed:\s*AValue\.'), Block);
  FRec.Note('c09', TD1.M(Block, '<!-- drag-lint:auto BEGIN -->') and TD1.M(Block, 'Called from:.*summaryonly\.UseEcho3'), Block);
  var Before: TBytes:= TFile.ReadAllBytes(Target);
  TD1.Idx(Src, Db, FWork);
  var R2: TDLProcResult:= TD1.Spawn(['document', '--qname', 'summaryonly.Echo3', '--db', Db, '--apply', '--json'], FWork);
  FRec.Note('c10', TD1.M(R2.StdOut, '"edits":0'), R2.StdOut);
  FRec.Note('c11', TD1.M(R2.StdOut, '"applied":false'), R2.StdOut);
  FRec.Note('c12', TT53.BytesEqual(Before, Target));
end;

procedure TDLT5as3SummaryOnlyTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as3SummaryOnlyTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as3SummaryOnlyTest);

end.
