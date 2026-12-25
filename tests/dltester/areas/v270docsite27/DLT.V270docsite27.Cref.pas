unit DLT.V270docsite27.Cref;

/// <summary>doc-cref-unresolved: which crefs of a doc comment are reported, with and without a library index.</summary>
/// <remarks>Fixture tests\lint-project\v270-doc-cref: app\uCref.pas is the unit under test. A line with HIT must carry the
/// rule in every run, a line with HIT-LIB only when the library index is there; every other line must stay silent.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>Lint runs over the fixture, and the reader of the notations.</summary>
  [TestFixture]
  [Category('v270docsite27')]
  TDLDocCrefTest = class
  strict private
    FFx: TT4e7Fx;
    function Found(const pArgs: array of string): string;
    function Marked(const pMarks: array of string): string;
  public
    /// <summary>Indexes the library and the project of the fixture.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Without a library index only a member that its own project type cannot have is reported.</summary>
    [Test] procedure ProjectIndexAlone;
    /// <summary>With the library index a name that is declared nowhere is reported too.</summary>
    [Test] procedure WithLibraryIndex;
    /// <summary>`lint` of the one file answers the same as lint-all.</summary>
    [Test] procedure LintOfOneFile;
    /// <summary>The message names the missing part and the one declaration that has the name now.</summary>
    [Test] procedure MessageNamesTheReplacement;
    /// <summary>The notations a cref can have.</summary>
    [Test]
    [TestCase('plain', 'TFoo.Bar,0,,TFoo.Bar')]
    [TestCase('unit mark', 'Some.Unit|TFoo.Bar,0,Some.Unit,TFoo.Bar')]
    [TestCase('prefix and parameters', 'M:U.TFoo.Bar(System.Integer),0,,U.TFoo.Bar')]
    [TestCase('nested type parameters', 'TList&lt;TPair&lt;K;V&gt;&gt;.Add,0,,TList.Add')]
    [TestCase('type parameter count', 'System.List`1.Add/2,0,,System.List.Add')]
    [TestCase('help topic', 'Z:index_events,1,,')]
    [TestCase('a sentence', 'the old class,2,,')]
    [TestCase('empty', ',2,,')]
    procedure Notation(const pCref: string; pKind: Integer; const pUnit, pName: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Paths,
  DRagLint.Doc.Cref;

const
  RULE = 'doc-cref-unresolved';
  FIXTURE = 'tests\lint-project\v270-doc-cref';
  UNIT_FILE = 'src\app\uCref.pas';

procedure TDLDocCrefTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v270cref');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), FFx.P('src'));
  FFx.Put('cfg.json', '{}');
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('src\lib'), '--db', FFx.P('lib.sqlite')]).Code, 'library index');
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('src\app'), '--db', FFx.P('app.sqlite')]).Code, 'project index');
end;

procedure TDLDocCrefTest.TearDown;
begin
  FFx.Free;
end;

{ the lines of the fixture unit the rule reports, comma separated }
function TDLDocCrefTest.Found(const pArgs: array of string): string;
begin
  var Args: TArray<string>:= [];
  for var A in pArgs do
    Args:= Args + [A];
  var Res:= FFx.Run(Args + ['--rule', RULE, '--json', '--quiet', '--config', FFx.P('cfg.json')]);
  var Doc:= TJSONObject.ParseJSONValue(Res.Out);
  var Lines:= TStringList.Create;
  try
    Assert.IsTrue(Doc is TJSONArray, 'a JSON array: ' + Res.Out);
    for var F in TJSONArray(Doc) do
      if F.GetValue<string>('file_path').EndsWith('uCref.pas', True) then
        Lines.Add(IntToStr(F.GetValue<Integer>('start_line')));
    Result:= Lines.CommaText;
  finally
    Lines.Free;
    Doc.Free;
  end;
end;

function TDLDocCrefTest.Marked(const pMarks: array of string): string;
begin
  var Text:= TFile.ReadAllLines(FFx.P(UNIT_FILE));
  var Lines:= TStringList.Create;
  try
    for var I:= 0 to High(Text) do
      for var Mark in pMarks do
        if Text[I].EndsWith(Mark) or Text[I].EndsWith(Mark + '</exception>') then
          Lines.Add(IntToStr(I + 1));
    Result:= Lines.CommaText;
    Assert.IsTrue(Lines.Count > 1, 'control: the fixture has marks');
  finally
    Lines.Free;
  end;
end;

procedure TDLDocCrefTest.ProjectIndexAlone;
begin
  Assert.AreEqual(Marked(['HIT']), Found(['lint-all', '--db', FFx.P('app.sqlite'), '--library-db', 'none']));
end;

procedure TDLDocCrefTest.WithLibraryIndex;
begin
  Assert.AreEqual(Marked(['HIT', 'HIT-LIB']), Found(['lint-all', '--db', FFx.P('app.sqlite'), '--library-db', FFx.P('lib.sqlite')]));
end;

procedure TDLDocCrefTest.LintOfOneFile;
begin
  Assert.AreEqual(Marked(['HIT']), Found(['lint', FFx.P(UNIT_FILE), '--db', FFx.P('app.sqlite')]));
end;

procedure TDLDocCrefTest.MessageNamesTheReplacement;
begin
  var Text:= FFx.P(UNIT_FILE);
  TFile.WriteAllText(Text, TFile.ReadAllText(Text).Replace('TInvoice.PostAll', 'TInvoice.Silent'));
  Assert.AreEqual(0, FFx.Run(['index', FFx.P('src\app'), '--db', FFx.P('app.sqlite')]).Code);
  var Res:= FFx.Run(['lint-all', '--db', FFx.P('app.sqlite'), '--rule', RULE, '--config', FFx.P('cfg.json')]);
  Assert.Contains(Res.Out, 'The doc comment of ''TReader'' refers to ''TInvoice.Silent'': ''TInvoice'' has no ''Silent''; ' +
    'the project has uCref.TReader.Silent');
end;

procedure TDLDocCrefTest.Notation(const pCref: string; pKind: Integer; const pUnit, pName: string);
begin
  var U, N: string;
  Assert.AreEqual<Integer>(pKind, Ord(ParseCref(pCref, U, N)));
  Assert.AreEqual(pUnit, U);
  Assert.AreEqual(pName, N);
end;

// positive-control: doc-cref-unresolved
initialization
  TDUnitX.RegisterTestFixture(TDLDocCrefTest);

end.
