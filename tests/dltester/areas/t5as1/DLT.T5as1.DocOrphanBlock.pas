unit DLT.T5as1.DocOrphanBlock;

/// <summary>doc-orphan-block: a stacked pair of auto blocks is reported on the first block, ordinary blocks are silent (run_doc_orphan_block.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_orphan_block.ps1 (5 tests, one per Check). Category t5as1.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as1.Common;

type
  /// <summary>doc-orphan-block findings of four small units (run_doc_orphan_block.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as1')]
  TDLT5as1DocOrphanBlockTest = class
  strict private
    FWork: string;
    FRec: TT5Rec;
  public
    /// <summary>Stages the four units and lints each once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('a stacked pair is reported', 'c01')]
    [TestCase('it anchors on the FIRST block -- the one to delete', 'c02')]
    [TestCase('a stacked pair with DIFFERING content is reported', 'c03')]
    [TestCase('two blocks with their own declarations are silent', 'c04')]
    [TestCase('a single block is silent', 'c05')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

/// <summary>The doc-orphan-block finding lines `lint &lt;file&gt;` prints for one unit.</summary>
function OrphanFindings(const pFile, pWork: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in TD1.Lines(TT5.StdOut(['lint', pFile], pWork)) do
    if TD1.M(L, '\] doc-orphan-block:') then
      Result:= Result + [L];
end;

procedure TDLT5as1DocOrphanBlockTest.SetupFixture;
begin
  FRec:= TT5Rec.Create;
  var Src: string;
  FWork:= TT5.StageFx('t5orph', ['Stacked.pas', 'Normal.pas', 'Single.pas', 'StackedDiff.pas'], Src);
  var St: TArray<string>:= OrphanFindings(Src + '\Stacked.pas', FWork);
  FRec.Note('c01', Length(St) = 1, 'got ' + IntToStr(Length(St)));
  FRec.Note('c02', (Length(St) = 1) and TD1.M(St[0], 'Stacked\.pas:7:'), if Length(St) > 0 then St[0].Trim else '(no finding)');
  var Sd: TArray<string>:= OrphanFindings(Src + '\StackedDiff.pas', FWork);
  FRec.Note('c03', Length(Sd) = 1, 'got ' + IntToStr(Length(Sd)));
  var Nm: TArray<string>:= OrphanFindings(Src + '\Normal.pas', FWork);
  FRec.Note('c04', Length(Nm) = 0, 'got ' + IntToStr(Length(Nm)));
  var Sg: TArray<string>:= OrphanFindings(Src + '\Single.pas', FWork);
  FRec.Note('c05', Length(Sg) = 0, 'got ' + IntToStr(Length(Sg)));
end;

procedure TDLT5as1DocOrphanBlockTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as1DocOrphanBlockTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as1DocOrphanBlockTest);

end.
