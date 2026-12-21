unit DLT.T5as3.ReturnsMerge;

/// <summary>Free-function Overload fact and mined returns shown in the doc even beside a hand-written returns tag (run_doc_returns_merge.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_returns_merge.ps1 (9 tests, one per Check). Category t5as3.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as3.Common;

type
  /// <summary>Overload fact, hand-written returns kept, mined returns merged, idempotent (run_doc_returns_merge.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as3')]
  TDLT5as3ReturnsMergeTest = class
  strict private
    FWork: string;
    FRec: TT53Rec;
  public
    /// <summary>Stages docret.pas and runs index, apply, re-index, apply once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('apply #1: exit 0', 'c01')]
    [TestCase('Pick(Integer) has an Overload line', 'c02')]
    [TestCase('Pick(string) has an Overload line', 'c03')]
    [TestCase('no spurious self Calls: Pick', 'c04')]
    [TestCase('Doubler keeps its hand-written <returns>', 'c05')]
    [TestCase('Doubler gains a managed Returns: fact line', 'c06')]
    [TestCase('Flag has Observed cases in the <returns> tag', 'c07')]
    [TestCase('Flag has NO separate Returns: fact line', 'c08')]
    [TestCase('IDEMPOTENT: file bytes identical after run 2 vs run 1', 'c09')]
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

procedure TDLT5as3ReturnsMergeTest.SetupFixture;
begin
  FRec:= TT53Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5docret', ['tests\autodoc\fixtures\docret\docret.pas'], Src);
  var Target: string:= Src + '\docret.pas';
  var Db: string:= FWork + '\docret.sqlite';
  TD1.Idx(Src, Db, FWork);
  FRec.Note('c01', TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork).ExitCode = 0);
  var Lines: TArray<string>:= TD1.Lines(TD1.Get(Target));
  var PickInt: string:= TD1.BlockAbove(Lines, '^function Pick\(A: Integer\)');
  var PickStr: string:= TD1.BlockAbove(Lines, '^function Pick\(const A: string\)');
  FRec.Note('c02', TD1.M(PickInt, 'Overload \d of 2'), PickInt);
  FRec.Note('c03', TD1.M(PickStr, 'Overload \d of 2'), PickStr);
  FRec.Note('c04', not TD1.M(PickInt, 'Calls:.*\bPick\b'), PickInt);
  var Dbl: string:= TD1.BlockAbove(Lines, '^function Doubler\(');
  FRec.Note('c05', TD1.M(Dbl, '<returns>The doubled value\.</returns>'), Dbl);
  FRec.Note('c06', TD1.M(Dbl, 'Returns: X \* 2'), Dbl);
  var Flag: string:= TD1.BlockAbove(Lines, '^function Flag\(');
  FRec.Note('c07', TD1.M(Flag, TRegEx.Escape('<returns><!-- drag-lint:auto -->') + '(?:[^<]*-- )?Observed:.*</returns>'), Flag);
  FRec.Note('c08', not TD1.M(Flag, '///\s*Returns:'), Flag);
  var Bytes1: TBytes:= TFile.ReadAllBytes(Target);
  TD1.Idx(Src, Db, FWork);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork);
  FRec.Note('c09', TT53.BytesEqual(Bytes1, Target));
end;

procedure TDLT5as3ReturnsMergeTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as3ReturnsMergeTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as3ReturnsMergeTest);

end.
