unit DLT.T5as3.ValuetagCaller;

/// <summary>A value+example tag block with a caller is repaired on the first apply, keeps both tags, adds the facts block and is a fixed point (run_doc_p3_valuetag_caller.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_p3_valuetag_caller.ps1 (10 tests, one per Check). Category t5as3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as3.Common;

type
  /// <summary>document --qname --apply on HasValueAndExample (run_doc_p3_valuetag_caller.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as3')]
  TDLT5as3ValuetagCallerTest = class
  strict private
    FWork: string;
    FRec: TT53Rec;
  public
    /// <summary>Stages valuetag_caller.pas and drives the engine once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('index exits 0', 'c01')]
    [TestCase('apply exits 0', 'c02')]
    [TestCase('1. action = extended (repair branch on the FIRST apply)', 'c03')]
    [TestCase('1. edits = 2 (delete+insert pair)', 'c04')]
    [TestCase('2. hand-written <value> survives VERBATIM on its own line', 'c05')]
    [TestCase('2. ...and EXACTLY once (carried through, never duplicated)', 'c06')]
    [TestCase('3. hand-written <example> still survives verbatim', 'c07')]
    [TestCase('4. a NEW facts block with Called from: is present', 'c08')]
    [TestCase('5. second apply cycle: action = unchanged (a stable fixed point)', 'c09')]
    [TestCase('5. second apply cycle: file byte-identical', 'c10')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

procedure TDLT5as3ValuetagCallerTest.SetupFixture;
begin
  FRec:= TT53Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5valuetag', ['tests\autodoc\fixtures\docp3\valuetag_caller.pas'], Src);
  var Target: string:= Src + '\valuetag_caller.pas';
  var Db: string:= FWork + '\valuetagcaller.sqlite';
  const Qn: string = 'valuetag_caller.HasValueAndExample';
  FRec.Note('c01', TD1.Idx(Src, Db, FWork) = 0);
  var R: TDLProcResult:= TD1.Spawn(['document', '--qname', Qn, '--db', Db, '--apply', '--json'], FWork);
  FRec.Note('c02', R.ExitCode = 0);
  FRec.Note('c03', TD1.M(R.StdOut, '"action":"extended"'), R.StdOut);
  FRec.Note('c04', TD1.M(R.StdOut, '"edits":2'), R.StdOut);
  var Text: string:= TD1.Get(Target);
  FRec.Note('c05', Text.Contains(#10 + '/// <value>Hand-written; must survive.</value>'), Text);
  FRec.Note('c06', TT53.Count(Text, '<value>Hand-written; must survive\.</value>') = 1, Text);
  FRec.Note('c07', Text.Contains('/// <example>Example text.</example>'), Text);
  FRec.Note('c08', TD1.M(Text, '<!-- drag-lint:auto BEGIN -->') and TD1.M(Text, 'Called from:.*valuetag_caller\.CallsHasValueAndExample'), Text);
  var After1: TBytes:= TFile.ReadAllBytes(Target);
  TD1.Idx(Src, Db, FWork);
  var R2: TDLProcResult:= TD1.Spawn(['document', '--qname', Qn, '--db', Db, '--apply', '--json'], FWork);
  FRec.Note('c09', TD1.M(R2.StdOut, '"action":"unchanged"'), R2.StdOut);
  FRec.Note('c10', TT53.BytesEqual(After1, Target));
end;

procedure TDLT5as3ValuetagCallerTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as3ValuetagCallerTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as3ValuetagCallerTest);

end.
