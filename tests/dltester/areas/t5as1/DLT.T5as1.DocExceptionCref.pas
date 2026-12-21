unit DLT.T5as1.DocExceptionCref;

/// <summary>Mined raises are emitted as real exception cref tags (not a Raises: line) and a deleted raise deletes its generated tag (run_doc_exception_cref.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_exception_cref.ps1 (18 tests, one per Check). Category t5as1.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: DUnitX is outside the lane index
  DLT.T5as1.Common;

type
  /// <summary>Exception cref generation and its ownership pin (run_doc_exception_cref.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as1')]
  TDLT5as1DocExceptionCrefTest = class
  strict private
    FWork: string;
    FRec: TT5Rec;
  public
    /// <summary>Stages the fixture and runs both phases once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('index exits 0', 'c01')]
    [TestCase('document --apply exits 0', 'c02')]
    [TestCase('Fresh gets exception cref EFreshError', 'c03')]
    [TestCase('...and it carries the engine ownership marker', 'c04')]
    [TestCase('...and the mined raise message is carried', 'c05')]
    [TestCase('TwoKinds gets a tag for EAlpha', 'c06')]
    [TestCase('TwoKinds gets a tag for EBeta', 'c07')]
    [TestCase('no "Raises:" fact line survives anywhere in the file', 'c08')]
    [TestCase('HandDoc keeps its hand-written description verbatim', 'c09')]
    [TestCase('HandDoc does NOT get a second, engine-generated tag for the same cref', 'c10')]
    [TestCase('the hand-written tag gains NO ownership marker', 'c11')]
    [TestCase('CONTROL: Quiet (raises nothing) gains no exception tag', 'c12')]
    [TestCase('IDEMPOTENT: reindex + a second --apply is byte-identical', 'c13')]
    [TestCase('every emitted /// line is 7-bit ASCII', 'c14')]
    [TestCase('PHASE 2 SETUP: the raise really is gone from the body', 'c15')]
    [TestCase('the engine-generated exception cref EFreshError is REMOVED', 'c16')]
    [TestCase('CONTROL: the hand-written EAlreadyDocumented tag still survives phase 2', 'c17')]
    [TestCase('CONTROL: EAlpha/EBeta (still raised) keep their tags', 'c18')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  DLT.WorkDir,
  DLT.Doc1.Util;

/// <summary>The text of the six lines above each line matching "procedure Quiet;" plus the line itself (the runner's Select-String -Context 6,0).</summary>
function QuietContext(const pText: string): string;
begin
  Result:= '';
  var Lines: TArray<string>:= TD1.Lines(pText);
  for var I: Integer:= 0 to High(Lines) do
    if TD1.M(Lines[I], 'procedure Quiet;') then
      for var J: Integer:= Max(0, I - 6) to I do  // dl:ok magic-literal@463c -- REVIEWED 2026-12-07 DTEST5A: fixture literal or runner threshold mirrored 1:1 from the runner
        Result:= Result + Lines[J] + #10;
end;

/// <summary>Whether any /// line holds a character above 126.</summary>
function HasNonAsciiDoc(const pText: string): Boolean;
begin
  Result:= False;
  for var L: string in TD1.Lines(pText) do
    if L.TrimLeft.StartsWith('///') then
      for var C: Char in L do
        if Ord(C) > 126 then Exit(True);  // dl:ok large-magic-number@9bf0, magic-literal@9bf0 -- REVIEWED 2026-12-07 DTEST5A: fixture literal mirrored 1:1 from the runner; fixture literal or runner threshold mirrored 1:1 from the runner
end;

procedure TDLT5as1DocExceptionCrefTest.SetupFixture;
begin
  FRec:= TT5Rec.Create;
  var Src: string;
  FWork:= TT5.StageFx('t5cref', ['excgen.pas'], Src);
  var Target: string:= Src + '\excgen.pas';
  var Db: string:= FWork + '\e.sqlite';
  FRec.Note('c01', TD1.Spawn(['index', Src, '--db', Db, '--quiet'], FWork).ExitCode = 0);
  FRec.Note('c02', TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork).ExitCode = 0);
  var Md5First: string:= TD1.Md5(Target);
  var Text: string:= TD1.Get(Target);
  FRec.Note('c03', TD1.M(Text, '<exception cref="EFreshError">'), Text);
  FRec.Note('c04', TD1.M(Text, '<exception cref="EFreshError"><!-- drag-lint:auto( exc)? -->'), Text);
  FRec.Note('c05', TD1.M(Text, '<exception cref="EFreshError"><!-- drag-lint:auto exc -->boom</exception>'), Text);
  FRec.Note('c06', TD1.M(Text, '<exception cref="EAlpha">'));
  FRec.Note('c07', TD1.M(Text, '<exception cref="EBeta">'));
  FRec.Note('c08', not TD1.M(Text, 'Raises:'), Text);
  FRec.Note('c09', TD1.M(Text, '<exception cref="EAlreadyDocumented">Explained by a human\.</exception>'), Text);
  FRec.Note('c10', TT5.Count(Text, '<exception cref="EAlreadyDocumented"') = 1, 'count=' + IntToStr(TT5.Count(Text, '<exception cref="EAlreadyDocumented"')));
  FRec.Note('c11', not TD1.M(Text, '<exception cref="EAlreadyDocumented"><!-- drag-lint:auto -->'));
  var Quiet: string:= QuietContext(Text);
  FRec.Note('c12', not TD1.M(Quiet, '<exception'), Quiet);
  TD1.Spawn(['index', Src, '--db', Db, '--quiet'], FWork);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork);
  FRec.Note('c13', TD1.Md5(Target) = Md5First, 'first=' + Md5First + ' second=' + TD1.Md5(Target));
  FRec.Note('c14', not HasNonAsciiDoc(TD1.Get(Target)));
  { phase 2: delete the raise from the body, reindex, re-apply }
  var After: string:= TD1.Get(Target).Replace('raise EFreshError.Create(''boom'');', 'Exit;');
  TFile.WriteAllText(Target, After, TEncoding.ASCII);
  FRec.Note('c15', not TD1.M(TD1.Get(Target), 'EFreshError\.Create'));
  TD1.Spawn(['index', Src, '--db', Db, '--quiet'], FWork);
  TD1.Spawn(['document', '--unit', Target, '--db', Db, '--apply'], FWork);
  var Text2: string:= TD1.Get(Target);
  FRec.Note('c16', not TD1.M(Text2, '<exception cref="EFreshError"'), Text2);
  FRec.Note('c17', TD1.M(Text2, '<exception cref="EAlreadyDocumented">Explained by a human\.</exception>'), Text2);
  FRec.Note('c18', TD1.M(Text2, '<exception cref="EAlpha">') and TD1.M(Text2, '<exception cref="EBeta">'), Text2);
end;

procedure TDLT5as1DocExceptionCrefTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as1DocExceptionCrefTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as1DocExceptionCrefTest);

end.
