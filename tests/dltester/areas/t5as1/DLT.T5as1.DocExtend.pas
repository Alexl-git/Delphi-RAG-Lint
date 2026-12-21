unit DLT.T5as1.DocExtend;

/// <summary>document EXTEND: hand prose preserved, managed bits added, hand remarks kept line by line (run_doc_extend.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_extend.ps1 (8 tests, one per Check). Category t5as1.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as1.Common;

type
  /// <summary>document EXTEND on Compute(X, Y) (run_doc_extend.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as1')]
  TDLT5as1DocExtendTest = class
  strict private
    FWork: string;
    FRec: TT5Rec;
  public
    /// <summary>Stages the fixture and runs the engine once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('apply: reports extended', 'c01')]
    [TestCase('preserved: hand summary "Real prose." verbatim', 'c02')]
    [TestCase('preserved: hand param "Real param desc." verbatim (no AUTO_MARK)', 'c03')]
    [TestCase('v(PHASE A3, D-3): ADDED -- param Y gets an engine-marked tag with an empty body', 'c04')]
    [TestCase('multi-line prose: "/// First remark line." survives on its own line', 'c05')]
    [TestCase('multi-line prose: "/// Second remark line." survives on its own line', 'c06')]
    [TestCase('inserted: managed facts block with Called from: doc_extend.UseCompute', 'c07')]
    [TestCase('structure: exactly one remarks open tag (prose + facts share one block)', 'c08')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.FX,
  DLT.Doc1.Util;

/// <summary>Number of lines whose trimmed text equals pWanted.</summary>
function CountLines(const pLines: TArray<string>; const pWanted: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if L.Trim = pWanted then Inc(Result);
end;

procedure TDLT5as1DocExtendTest.SetupFixture;
begin
  FRec:= TT5Rec.Create;
  var Src: string;
  FWork:= TFX.Stage('t5ext', ['tests\autodoc\fixtures\doc_extend.pas'], Src);
  var Target: string:= Src + '\doc_extend.pas';
  var Db: string:= FWork + '\ext.sqlite';
  TD1.Idx(Src, Db, FWork);
  var Ap: string:= TT5.StdOut(['document', '--qname', 'doc_extend.Compute', '--db', Db, '--apply'], FWork);
  FRec.Note('c01', TD1.M(Ap, 'doc: extended -- \d+ edit\(s\) applied'), Ap);
  var Txt: string:= TD1.Get(Target);
  var Lines: TArray<string>:= TD1.Lines(Txt);
  FRec.Note('c02', Txt.Contains('/// <summary>Real prose.</summary>'));
  FRec.Note('c03', Txt.Contains('/// <param name="X">Real param desc.</param>') and
    not TD1.M(Txt, TRegEx.Escape('<param name="X">') + '.*' + TRegEx.Escape('<!-- drag-lint:auto -->')));
  FRec.Note('c04', TD1.M(Txt, TRegEx.Escape('<param name="Y"><!-- drag-lint:auto type -->Integer</param>')), Txt);
  FRec.Note('c05', CountLines(Lines, '/// First remark line.') = 1);
  FRec.Note('c06', CountLines(Lines, '/// Second remark line.') = 1);
  FRec.Note('c07', Txt.Contains('<!-- drag-lint:auto BEGIN -->') and TD1.M(Txt, 'Called from:.*doc_extend\.UseCompute'), Txt);
  FRec.Note('c08', TT5.Count(Txt, '///\s*<remarks>') = 1, 'remarks tags=' + IntToStr(TT5.Count(Txt, '///\s*<remarks>')));
end;

procedure TDLT5as1DocExtendTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as1DocExtendTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as1DocExtendTest);

end.
