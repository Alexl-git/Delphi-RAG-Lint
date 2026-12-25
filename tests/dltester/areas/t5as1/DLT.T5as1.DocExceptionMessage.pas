unit DLT.T5as1.DocExceptionMessage;

/// <summary>Exception tags carry the raise message (same line and wrapped), comments are not code, computed messages are pinned, re-raise is not a raise (run_doc_exception_message.ps1 twin).</summary>
/// <remarks>Twin of tests\autodoc\run_doc_exception_message.ps1 (18 tests, one per Check). Category t5as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5as1.Common;

type
  /// <summary>Exception message mining on the excmsg fixture (run_doc_exception_message.ps1 twin).</summary>
  [TestFixture]
  [Category('t5as1')]
  TDLT5as1DocExceptionMessageTest = class
  strict private
    FWork: string;
    FRec: TT5Rec;
  public
    /// <summary>Stages the fixture and renders every symbol once; the tests read the recorded checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('fixture indexed', 'c01')]
    [TestCase('POSITIVE CONTROL: SameLine produced an exception cref="Exception"', 'c02')]
    [TestCase('same-line message is captured', 'c03')]
    [TestCase('WRAPPED message is captured (literal on a LATER line than the raise)', 'c04')]
    [TestCase('brace-commented raise does NOT appear', 'c05')]
    [TestCase('line-commented raise does NOT appear', 'c06')]
    [TestCase('InComments emits NO exception tag at all', 'c07')]
    [TestCase('NoRaise emits NO exception tag (and calls no RESOLVABLE raiser)', 'c08')]
    [TestCase('concatenated message captures the FIRST literal only, trimmed (head)', 'c09')]
    [TestCase('concatenated message does NOT invent the runtime value', 'c10')]
    [TestCase('Format(...) message captures the format STRING (formatted %s)', 'c11')]
    [TestCase('both messages of the same class are present', 'c12')]
    [TestCase('they are joined into ONE exception cref tag, not two', 'c13')]
    [TestCase('doc-drift still answers for this fixture', 'c14')]
    [TestCase('a routine whose only raise is a re-raise emits NO exception cref', 'c15')]
    [TestCase('and it does not adopt the handler''s on E: Exception class', 'c16')]
    [TestCase('CONTROL: the same shape WITH a real raise does emit its exception', 'c17')]
    [TestCase('CONTROL: and it reports the real message, not the re-raise', 'c18')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.WorkDir,
  DLT.Doc1.Util;

procedure TDLT5as1DocExceptionMessageTest.SetupFixture;
begin
  FRec:= TT5Rec.Create;
  var Src: string;
  FWork:= TT5.StageFx('t5excmsg', ['excmsg.pas'], Src);
  var Db: string:= FWork + '\excmsg.sqlite';
  TD1.Spawn(['index', Src, '--db', Db], FWork);
  FRec.Note('c01', TFile.Exists(Db));
  var Same: string:= TT5.DocFor('excmsg.SameLine', Db, FWork);
  var Wrap: string:= TT5.DocFor('excmsg.Wrapped', Db, FWork);
  var Cmt: string:= TT5.DocFor('excmsg.InComments', Db, FWork);
  var None: string:= TT5.DocFor('excmsg.NoRaise', Db, FWork);
  var Cat: string:= TT5.DocFor('excmsg.Concatenated', Db, FWork);
  var Fmt: string:= TT5.DocFor('excmsg.Formatted', Db, FWork);
  FRec.Note('c02', TD1.M(Same, '<exception cref="Exception">'), 'no exception tag at all; every message assertion would be vacuous');
  FRec.Note('c03', TD1.M(TT5.FlatDoc(Same), 'pipe creation failed'), Same);
  FRec.Note('c04', TD1.M(TT5.FlatDoc(Wrap), 'CreateProcessW failed: %d'), Wrap);
  FRec.Note('c05', not TD1.M(Cmt, 'from a brace comment'), Cmt);
  FRec.Note('c06', not TD1.M(Cmt, 'from a line comment'), Cmt);
  FRec.Note('c07', not TD1.M(Cmt, '<exception cref='), Cmt);
  FRec.Note('c08', not TD1.M(None, '<exception cref='), None);
  FRec.Note('c09', TD1.M(TT5.FlatDoc(Cat), '-->head</exception>'), Cat);
  FRec.Note('c10', not TD1.M(Cat, 'head tail'), Cat);
  FRec.Note('c11', TD1.M(TT5.FlatDoc(Fmt), 'formatted %s'), Fmt);
  var Twice: string:= TT5.DocFor('excmsg.TwiceOneClass', Db, FWork);
  FRec.Note('c12', TD1.M(TT5.FlatDoc(Twice), 'first failure mode') and TD1.M(TT5.FlatDoc(Twice), 'second failure mode: %d'), Twice);
  FRec.Note('c13', TT5.Count(Twice, '<exception cref=') = 1, Twice);
  var Drift: TDLProcResult:= TD1.Spawn(['doc-drift', '--qname', 'excmsg.Wrapped', '--db', Db, '--json'], FWork);
  { nothing is written by DocFor, so Wrapped has no comment: the answer is that, or a findings document. 'symbol not found' is neither }
  var Answered: Boolean:= (Drift.ExitCode in [0, 1]) and (Drift.StdOut.Contains('no doc-comment on: excmsg.Wrapped')
    or Drift.StdOut.Contains('"qname":"excmsg.Wrapped"'));
  FRec.Note('c14', Answered, 'doc-drift did not answer for excmsg.Wrapped: ' + Drift.StdOut);
  var Reraise: string:= TT5.DocFor('excmsg.ReRaiseOnly', Db, FWork);
  FRec.Note('c15', not TD1.M(TT5.FlatDoc(Reraise), '<exception'), Reraise);
  FRec.Note('c16', not TD1.M(TT5.FlatDoc(Reraise), 'cref="Exception"'), Reraise);
  var Both: string:= TT5.DocFor('excmsg.ReRaiseAfterOwn', Db, FWork);
  FRec.Note('c17', TD1.M(TT5.FlatDoc(Both), '<exception cref="Exception"'), Both);
  FRec.Note('c18', TD1.M(TT5.FlatDoc(Both), 'its own failure'), Both);
end;

procedure TDLT5as1DocExceptionMessageTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
  FRec.Free;
end;

procedure TDLT5as1DocExceptionMessageTest.Check(const pId: string);
begin
  FRec.Verify(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as1DocExceptionMessageTest);

end.
