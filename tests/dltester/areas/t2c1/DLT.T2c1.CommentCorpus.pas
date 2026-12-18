unit DLT.T2c1.CommentCorpus;

/// <summary>Comment prose is searchable via `query --text`: each of the four comment forms (// in a body,
/// brace block, paren-star, trailing //, /// doc) is found with the right kind, string literals still behave
/// as before, --kind separates comment from literal, a compiler directive is not prose, and --substring
/// reaches comment text.</summary>
/// <remarks>Twin of tests\autotest\run_comment_corpus.ps1 (16 Checks -> 16 tests, same expectations).
/// Each marker phrase occurs exactly once in the fixture, which is written by the test and indexed as a
/// directory into a fresh scratch DB. Category t2c1.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_comment_corpus.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c1')]
  TDLT2cCommentCorpusTest = class
  strict private
    FWork: string;
    FDb: string;
    FIndexExit: Integer;
    function HitCount(const pPhrase: string; const pKind: string = ''): Integer;
    function KindOf(const pPhrase: string): string;
  public
    /// <summary>Writes the fixture unit and indexes it.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The fixture indexed.</summary>
    [Test] procedure FixtureIndexed;
    /// <summary>A // comment inside a routine body is found.</summary>
    [Test] procedure SlashCommentInBodyFound;
    /// <summary>...and is reported as kind comment.</summary>
    [Test] procedure SlashCommentKindComment;
    /// <summary>A { } block comment is found.</summary>
    [Test] procedure BraceCommentFound;
    /// <summary>A (* *) comment is found.</summary>
    [Test] procedure ParenStarCommentFound;
    /// <summary>A trailing // comment after a field declaration is found.</summary>
    [Test] procedure TrailingCommentFound;
    /// <summary>A /// doc comment is found.</summary>
    [Test] procedure DocCommentFoundAsDoc;
    /// <summary>...and is reported as kind doc, NOT comment.</summary>
    [Test] procedure DocCommentKindDoc;
    /// <summary>Control: a string literal is still found.</summary>
    [Test] procedure LiteralStillFound;
    /// <summary>...still as kind literal.</summary>
    [Test] procedure LiteralKindLiteral;
    /// <summary>--kind literal does NOT return a comment phrase.</summary>
    [Test] procedure KindLiteralExcludesComment;
    /// <summary>--kind comment does NOT return a literal phrase.</summary>
    [Test] procedure KindCommentExcludesLiteral;
    /// <summary>--kind comment DOES return the comment phrase.</summary>
    [Test] procedure KindCommentReturnsComment;
    /// <summary>--kind literal still returns the literal phrase.</summary>
    [Test] procedure KindLiteralReturnsLiteral;
    /// <summary>A {$R ...} directive is NOT indexed as comment text.</summary>
    [Test] procedure DirectiveNotIndexed;
    /// <summary>--substring finds a fragment of a comment.</summary>
    [Test] procedure SubstringReachesComment;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Engine,
  DLT.WorkDir;

function TDLT2cCommentCorpusTest.HitCount(const pPhrase, pKind: string): Integer;
begin
  var Args: TArray<string>:= ['query', '--text', pPhrase, '--db', FDb, '--json'];
  if pKind <> '' then
    Args:= Args + ['--kind', pKind];
  var Raw: string:= TDLEngine.Run(Args, FWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  Result:= 0;
  if B < 0 then
    Exit;
  var A: TJSONArray:= TJSONObject.ParseJSONValue(Raw.Substring(B)) as TJSONArray;
  if A <> nil then
    try
      Result:= A.Count;
    finally
      A.Free;
    end;
end;

function TDLT2cCommentCorpusTest.KindOf(const pPhrase: string): string;
begin
  Result:= '';
  var Raw: string:= TDLEngine.Run(['query', '--text', pPhrase, '--db', FDb, '--json'], FWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  if B < 0 then
    Exit;
  var A: TJSONArray:= TJSONObject.ParseJSONValue(Raw.Substring(B)) as TJSONArray;
  if A <> nil then
    try
      if A.Count > 0 then
        Result:= (A.Items[0] as TJSONObject).GetValue<string>('kind');
    finally
      A.Free;
    end;
end;

procedure TDLT2cCommentCorpusTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('cmtcorpus');
  FDb:= TPath.Combine(FWork, 'corpus.sqlite');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'CommentCorpus.pas'),
    'unit CommentCorpus;'#10 +
    '{$R zebrafish_directive_marker.dfm}'#10 +
    #10 +
    'interface'#10 +
    #10 +
    'type'#10 +
    '  /// <summary>quokka doc marker for the corpus test</summary>'#10 +
    '  TCorpus = class'#10 +
    '    FValue: Integer;   // narwhal trailing marker'#10 +
    '    procedure Run;'#10 +
    '  end;'#10 +
    #10 +
    'implementation'#10 +
    #10 +
    'procedure TCorpus.Run;'#10 +
    'begin'#10 +
    '  // axolotl body slash marker'#10 +
    '  { pangolin brace block marker }'#10 +
    '  (* capybara paren star marker *)'#10 +
    '  WriteLn(''okapi literal marker'');'#10 +
    '  FValue := 1;'#10 +
    'end;'#10 +
    #10 +
    'end.'#10);
  // a DIRECTORY target against a fresh scratch DB is the library-shaped scan and is correct here
  FIndexExit:= TDLEngine.Run(['index', Src, '--db', FDb], FWork).ExitCode;
end;

procedure TDLT2cCommentCorpusTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2cCommentCorpusTest.FixtureIndexed;
begin
  Assert.AreEqual(0, FIndexExit, 'index exit code');
  Assert.IsTrue(TFile.Exists(FDb), 'the DB was created');
end;

procedure TDLT2cCommentCorpusTest.SlashCommentInBodyFound;
begin
  Assert.IsTrue(HitCount('axolotl body slash marker') >= 1, 'a // comment inside a routine BODY is found');
end;

procedure TDLT2cCommentCorpusTest.SlashCommentKindComment;
begin
  Assert.AreEqual('comment', KindOf('axolotl body slash marker'), 'reported as kind comment');
end;

procedure TDLT2cCommentCorpusTest.BraceCommentFound;
begin
  Assert.IsTrue(HitCount('pangolin brace block marker') >= 1, 'a { } block comment is found');
end;

procedure TDLT2cCommentCorpusTest.ParenStarCommentFound;
begin
  Assert.IsTrue(HitCount('capybara paren star marker') >= 1, 'a (* *) comment is found');
end;

procedure TDLT2cCommentCorpusTest.TrailingCommentFound;
begin
  Assert.IsTrue(HitCount('narwhal trailing marker') >= 1, 'a trailing // comment after a field declaration is found');
end;

procedure TDLT2cCommentCorpusTest.DocCommentFoundAsDoc;
begin
  Assert.IsTrue(HitCount('quokka doc marker') >= 1, 'a /// doc comment is found');
end;

procedure TDLT2cCommentCorpusTest.DocCommentKindDoc;
begin
  Assert.AreEqual('doc', KindOf('quokka doc marker'), '/// is reported as kind doc, NOT comment');
end;

procedure TDLT2cCommentCorpusTest.LiteralStillFound;
begin
  Assert.IsTrue(HitCount('okapi literal marker') >= 1, 'a string literal is still found');
end;

procedure TDLT2cCommentCorpusTest.LiteralKindLiteral;
begin
  Assert.AreEqual('literal', KindOf('okapi literal marker'), 'still as kind literal');
end;

procedure TDLT2cCommentCorpusTest.KindLiteralExcludesComment;
begin
  Assert.AreEqual(0, HitCount('axolotl body slash marker', 'literal'),
    '--kind literal must not return a comment phrase (else comments were indexed as literals)');
end;

procedure TDLT2cCommentCorpusTest.KindCommentExcludesLiteral;
begin
  Assert.AreEqual(0, HitCount('okapi literal marker', 'comment'), '--kind comment must not return a literal phrase');
end;

procedure TDLT2cCommentCorpusTest.KindCommentReturnsComment;
begin
  Assert.IsTrue(HitCount('axolotl body slash marker', 'comment') >= 1, '--kind comment returns the comment phrase');
end;

procedure TDLT2cCommentCorpusTest.KindLiteralReturnsLiteral;
begin
  Assert.IsTrue(HitCount('okapi literal marker', 'literal') >= 1, '--kind literal still returns the literal phrase');
end;

procedure TDLT2cCommentCorpusTest.DirectiveNotIndexed;
begin
  Assert.AreEqual(0, HitCount('zebrafish_directive_marker'), '{$R ...} is NOT indexed as comment text');
end;

procedure TDLT2cCommentCorpusTest.SubstringReachesComment;
begin
  var Raw: string:= TDLEngine.Run(['query', '--text', 'pangolin brace', '--substring', '--db', FDb, '--json'], FWork).StdOut;
  var B: Integer:= Raw.IndexOf('[');
  Assert.IsTrue(B >= 0, '--substring returns a JSON array');
  var A: TJSONArray:= TJSONObject.ParseJSONValue(Raw.Substring(B)) as TJSONArray;
  try
    Assert.IsTrue((A <> nil) and (A.Count >= 1), '--substring finds a fragment of a comment');
  finally
    A.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2cCommentCorpusTest);

end.
