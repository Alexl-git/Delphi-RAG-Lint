unit DLT.D2b3.FactsIgnoreCommentProse;

/// <summary>The Calls: and raises body scans do not harvest English words out of comments (run_doc_facts_ignore_comment_prose.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_facts_ignore_comment_prose.ps1 (6 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>document --apply on a routine whose comments hold call-looking prose.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3FactsIgnoreCommentProseTest = class
  strict private
    FWork: string;
    FCallsLine: string;
    FCrefs: string;
  public
    /// <summary>Stages the fixture and writes the facts block once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Brace-comment prose word "defect" is NOT a callee.</summary>
    [Test] procedure DefectNotCallee;
    /// <summary>Brace-comment prose word "so" is NOT a callee.</summary>
    [Test] procedure SoNotCallee;
    /// <summary>Star-paren prose word "pretend" is NOT a callee.</summary>
    [Test] procedure PretendNotCallee;
    /// <summary>CONTROL: Helper IS listed as a callee.</summary>
    [Test] procedure HelperIsCallee;
    /// <summary>EOnlyInProse (named only in a comment) has NO cref.</summary>
    [Test] procedure ProseClassNoCref;
    /// <summary>CONTROL: EReal (genuinely raised) IS documented.</summary>
    [Test] procedure RealClassHasCref;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.WorkDir;

const
  CFixture = '''
unit uProse2;
interface
type
  EReal = class(Exception);
  EOnlyInProse = class(Exception);
function Helper(const A: Integer): Integer;
function Worker(const A: Integer): Integer;
procedure Caller01;
implementation
uses System.SysUtils;
function Helper(const A: Integer): Integer;
begin
  Result := A + 1;
end;
function Worker(const A: Integer): Integer;
begin
  { This comment spans several lines on purpose, because the brace depth used to
    reset on every one of them.

    The defect (2026-08-14) was that prose like this was scanned as code, and
    so (in this case) two ordinary words became callees.

    It also claimed we raise EOnlyInProse here, which we never do. }
  (* A star-paren comment, which was not handled on any line at all. Let us
     pretend (briefly) that this reads as a call. *)
  Result := Helper(A);
  if Result < 0 then
    raise EReal.Create('negative');
end;
procedure Caller01;
begin
  Worker(1);
end;
end.
''';

procedure TDLD2b3FactsIgnoreCommentProseTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('d2b3prose');
  TD1.Put(FWork + '\uProse2.pas', CFixture);
  var Db: string:= FWork + '\fx.sqlite';
  TDLEngine.Run(['index', FWork, '--db', Db], FWork);
  TD1.Spawn(['document', '--qname', 'uProse2.Worker', '--db', Db, '--apply', '--no-backup'], FWork);
  var Text: string:= TRegEx.Replace(TD1.Get(FWork + '\uProse2.pas'), '</?para>', '');
  FCallsLine:= TD1.FirstLine(Text, '///\s*Calls:');
  for var M: TMatch in TRegEx.Matches(Text, '<exception cref="([^"]+)"') do
    FCrefs:= FCrefs + M.Groups[1].Value + ', ';
end;

procedure TDLD2b3FactsIgnoreCommentProseTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3FactsIgnoreCommentProseTest.DefectNotCallee;
begin
  Assert.IsFalse(TD1.M(FCallsLine, '\bdefect\b'), FCallsLine);
end;

procedure TDLD2b3FactsIgnoreCommentProseTest.SoNotCallee;
begin
  Assert.IsFalse(TD1.M(FCallsLine, '(?<![\w.])so(?![\w.])'), FCallsLine);
end;

procedure TDLD2b3FactsIgnoreCommentProseTest.PretendNotCallee;
begin
  Assert.IsFalse(TD1.M(FCallsLine, '\bpretend\b'), FCallsLine);
end;

procedure TDLD2b3FactsIgnoreCommentProseTest.HelperIsCallee;
begin
  Assert.IsTrue(TD1.M(FCallsLine, 'Helper'), FCallsLine);
end;

procedure TDLD2b3FactsIgnoreCommentProseTest.ProseClassNoCref;
begin
  Assert.IsFalse(TD1.M(FCrefs, 'EOnlyInProse'), FCrefs);
end;

procedure TDLD2b3FactsIgnoreCommentProseTest.RealClassHasCref;
begin
  Assert.IsTrue(TD1.M(FCrefs, 'EReal'), FCrefs);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3FactsIgnoreCommentProseTest);

end.
