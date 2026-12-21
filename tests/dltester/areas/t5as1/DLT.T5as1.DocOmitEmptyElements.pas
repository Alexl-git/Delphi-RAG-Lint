unit DLT.T5as1.DocOmitEmptyElements;

/// <summary>Prose elements with nothing to say are not written, empty unmarked ones are cleared, param tags stay structural, doc-param-no-description reports (run_doc_omit_empty_elements.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_omit_empty_elements.ps1 (11 tests, one per Check). Category t5as1.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as1.Common;

type
  /// <summary>Omit-empty-elements behaviour of document on the omitempty fixture (run_doc_omit_empty_elements.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as1')]
  TDLT5as1DocOmitEmptyElementsTest = class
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
    [TestCase('no empty summary anywhere', 'c01')]
    [TestCase('no empty returns anywhere', 'c02')]
    [TestCase('no TODO placeholder was substituted for an omitted element', 'c03')]
    [TestCase('Frozen''s unmarked empty summary is gone', 'c04')]
    [TestCase('a param the SOURCE describes gets a tag WITH its text', 'c05')]
    [TestCase('its undescribed neighbour AOther STILL gets a tag (structure mirrors the signature)', 'c06')]
    [TestCase('a hand-written summary with real prose survives verbatim', 'c07')]
    [TestCase('once settled, further index+apply passes are byte-identical', 'c08')]
    [TestCase('a param with a genuinely empty body is reported at WARNING', 'c09')]
    [TestCase('a param that HAS a description is not reported', 'c10')]
    [TestCase('no "has no param tag" drift -- the documenter wrote every tag', 'c11')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

procedure TDLT5as1DocOmitEmptyElementsTest.SetupFixture;
begin
  FRec:= TT5Rec.Create;
  var Src: string;
  FWork:= TT5.StageFx('t5omit', ['omitempty.pas'], Src);
  var Unit_: string:= Src + '\omitempty.pas';
  var Db: string:= FWork + '\omit.sqlite';
  TD1.Spawn(['index', Src, '--db', Db, '--quiet'], FWork);
  TD1.Spawn(['document', '--unit', Unit_, '--apply', '--db', Db], FWork);
  var Txt: string:= TD1.Get(Unit_);
  FRec.Note('c01', not TD1.M(Txt, '<summary>\s*</summary>'), Txt);
  FRec.Note('c02', not TD1.M(Txt, '<returns>\s*</returns>'), Txt);
  FRec.Note('c03', not TD1.M(Txt, 'TODO'), 'the ruling forbids the placeholder as well as the blank');
  FRec.Note('c04', not TD1.M(Txt, '<summary>\s*</summary>'), 'unmarked = treated as hand-written; an EMPTY one has nothing to preserve');
  FRec.Note('c05', TD1.M(Txt, '<param name="AWanted">.*the value to look for'), Txt);
  FRec.Note('c06', TD1.M(Txt, '<param name="AOther"'), Txt);
  FRec.Note('c07', TD1.M(Txt, '<summary>Kept verbatim: a human wrote this\.</summary>'), Txt);
  TD1.Spawn(['index', Src, '--db', Db, '--quiet'], FWork);
  TD1.Spawn(['document', '--unit', Unit_, '--apply', '--db', Db], FWork);
  var Settled: string:= TD1.Get(Unit_);
  TD1.Spawn(['index', Src, '--db', Db, '--quiet'], FWork);
  TD1.Spawn(['document', '--unit', Unit_, '--apply', '--db', Db], FWork);
  FRec.Note('c08', TD1.Get(Unit_) = Settled, 'a further index+apply pass changed the file');
  var Find: TArray<TT5Find>:= TT5.LintAll(Db, FWork);
  var Hit, Bad, Wanted, NoTag: Integer;
  Hit:= 0;
  Bad:= 0;
  Wanted:= 0;
  NoTag:= 0;
  for var F: TT5Find in Find do
  begin
    if F.Rule = 'doc-param-no-description' then
    begin
      if TD1.M(F.Message, 'AUntyped') then Inc(Hit);
      if F.Severity <> 'warning' then Inc(Bad);
      if TD1.M(F.Message, 'AWanted') then Inc(Wanted);
    end;
    if TD1.M(F.Message, 'has no <param> tag') then Inc(NoTag);
  end;
  FRec.Note('c09', (Hit >= 1) and (Bad = 0), Format('hit=%d non-warning=%d', [Hit, Bad]));
  FRec.Note('c10', Wanted = 0, Format('AWanted reported %d times', [Wanted]));
  FRec.Note('c11', NoTag = 0, Format('%d findings', [NoTag]));
end;

procedure TDLT5as1DocOmitEmptyElementsTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as1DocOmitEmptyElementsTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as1DocOmitEmptyElementsTest);

end.
